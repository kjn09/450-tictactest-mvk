package ch.bbw.m450.tictactoe.environment;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.regex.Pattern;
import java.util.concurrent.TimeUnit;

import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

/**
 * Umgebungspruefungen: Ist die Umgebung so konfiguriert, wie es die Umgebungsmatrix verlangt?
 * Die Tests lesen nur (HTTP GET und ein TCP-Verbindungsversuch) und veraendern nichts.
 * Die Zielumgebung kommt von aussen: System-Properties env.name (staging oder prod) und env.frontendUrl.
 * Es gibt keine fest verdrahteten Adressen. Gestartet mit: ./gradlew environmentTest (nicht Teil von ./gradlew test).
 * Tests, die nur fuer eine Umgebung gelten, werden in der anderen uebersprungen (Assumption) und nicht als bestanden gezaehlt.
 */
@Timeout(value = 20, unit = TimeUnit.SECONDS)
class EnvironmentTest {

	private static final String NAME = System.getProperty("env.name", "");
	private static final String FRONTEND_URL = System.getProperty("env.frontendUrl", "").replaceAll("/+$", "");
	private static final Pattern IPV4 = Pattern.compile("\\b\\d{1,3}(?:\\.\\d{1,3}){3}\\b");
	private static final HttpClient CLIENT = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();

	@BeforeAll
	static void targetEnvironmentIsGiven() {
		assertThat(NAME).as("System-Property env.name (staging oder prod), gesetzt ueber TARGET_ENV").isIn("staging", "prod");
		assertThat(FRONTEND_URL).as("System-Property env.frontendUrl, gesetzt ueber TARGET_FRONTEND_URL").startsWith("http");
	}

	@Test
	@DisplayName("TZ-U01: Das Frontend verwendet das Backend derselben Umgebung")
	void frontendUsesTheBackendOfTheSameEnvironment() throws Exception {
		var config = get("/config.js").body();
		var host = URI.create(FRONTEND_URL).getHost();

		assertThat(config).contains("consoleUrl", "versionUrl");
		// Entweder wird der Host des Frontends verwendet (window.location.hostname) oder genau dessen Adresse.
		// Eine andere fest eingetragene Adresse waere das Backend einer anderen Umgebung.
		var matcher = IPV4.matcher(config);
		while (matcher.find()) {
			assertThat(matcher.group()).as("Adresse in config.js").isEqualTo(host);
		}
	}

	@Test
	@DisplayName("TZ-U02: config.js nennt die Umgebung, auf der sie liegt")
	void configNamesTheEnvironment() throws Exception {
		var config = get("/config.js").body();
		var matcher = Pattern.compile("environment:\\s*\"([^\"]*)\"").matcher(config);

		assertThat(matcher.find()).as("config.js enthaelt environment").isTrue();
		assertThat(matcher.group(1)).isEqualTo(NAME);
	}

	@Test
	@DisplayName("TZ-U03: Auf staging ist der STAGING-Hinweis konfiguriert")
	void stagingShowsTheStagingBanner() throws Exception {
		assumeTrue("staging".equals(NAME), "gilt nur fuer staging");

		assertThat(get("/config.js").body()).contains("banner: \"STAGING\"");
	}

	@Test
	@DisplayName("TZ-U04: Auf prod ist kein STAGING-Hinweis sichtbar")
	void prodShowsNoStagingBanner() throws Exception {
		assumeTrue("prod".equals(NAME), "gilt nur fuer prod");

		for (var path : new String[] {"/", "/app.js", "/config.js"}) {
			assertThat(get(path).body().toUpperCase()).as("Inhalt von " + path).doesNotContain("STAGING");
		}
	}

	@Test
	@DisplayName("TZ-U05: Auf prod ist Port 22 von aussen nicht erreichbar")
	void prodHasNoSshFromOutside() {
		assumeTrue("prod".equals(NAME), "gilt nur fuer prod");

		assertThat(isPortOpen(22)).as("Port 22 auf prod offen").isFalse();
	}

	@Test
	@DisplayName("TZ-U06: Der interne ttyd-Port 7682 ist von aussen nicht erreichbar")
	void internalConsolePortIsNotExposed() {
		assertThat(isPortOpen(7682)).as("Port 7682 offen").isFalse();
	}

	@Test
	@DisplayName("TZ-U07: Auf prod gibt der Webserver keine internen Informationen preis")
	void prodRevealsNoServerVersion() throws Exception {
		assumeTrue("prod".equals(NAME), "gilt nur fuer prod");

		var response = get("/gibt-es-nicht", false);
		var server = response.headers().firstValue("Server").orElse("");

		assertThat(server).as("Header Server").doesNotContainPattern("\\d");
		assertThat(response.body()).as("Fehlerseite").doesNotContainIgnoringCase("nginx/");
	}

	private static HttpResponse<String> get(String path) throws IOException, InterruptedException {
		return get(path, true);
	}

	private static HttpResponse<String> get(String path, boolean expectOk) throws IOException, InterruptedException {
		var request = HttpRequest.newBuilder(URI.create(FRONTEND_URL + path)).timeout(Duration.ofSeconds(8)).GET().build();
		var response = CLIENT.send(request, HttpResponse.BodyHandlers.ofString());
		if (expectOk) {
			assertThat(response.statusCode()).as("HTTP-Status von " + path).isEqualTo(200);
		}
		return response;
	}

	private static boolean isPortOpen(int port) {
		var host = URI.create(FRONTEND_URL).getHost();
		try (var socket = new Socket()) {
			socket.connect(new InetSocketAddress(host, port), 3000);
			return true;
		} catch (IOException e) {
			return false;
		}
	}
}
