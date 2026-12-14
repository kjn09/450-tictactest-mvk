package ch.bbw.m450.tictactoe;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;

import org.assertj.core.api.WithAssertions;
import org.junit.jupiter.api.Test;

/**
 * Regressionstest zu F-06 (Release 1.8.0): Der Einleitungstext der Seite muss die Felder
 * so nennen, wie das Spiel sie verwendet (0 bis 8). Die anderen Tests rufen main() direkt
 * auf und sehen den Text im Frontend nicht.
 */
class FrontendTextTest implements WithAssertions {

	private static String indexHtmlOhneUmbrueche() throws IOException {
		return Files.readString(Path.of("frontend", "index.html")).replaceAll("\\s+", " ");
	}

	@Test
	void introductionNamesTheFieldsZeroToEight() throws IOException {
		assertThat(indexHtmlOhneUmbrueche()).contains("Felder 0 bis 8");
	}

	@Test
	void introductionDoesNotNumberTheFieldsOneToNine() throws IOException {
		assertThat(indexHtmlOhneUmbrueche()).doesNotContain("1 bis 9");
	}
}
