import QtQuick
import QtTest
import "../../contents/ui/core/Text.js" as Text

TestCase {
    name: "Text"

    function test_escapeHtml() {
        compare(Text.escapeHtml("A & B < C > D"), "A &amp; B &lt; C &gt; D");
        compare(Text.escapeHtml("plain"), "plain");
        compare(Text.escapeHtml(null), "");
        compare(Text.escapeHtml(undefined), "");
        compare(Text.escapeHtml(42), "42");
    }

    function test_plainText() {
        // Used for ToolTip.text, which Qt Quick Controls always parses as rich text.
        compare(Text.plainText('<img src="https://x">'), 'img src="https://x"');
        compare(Text.plainText("a < b > c"), "a  b  c");
        compare(Text.plainText("plain"), "plain");
        compare(Text.plainText(null), "");
        compare(Text.plainText(undefined), "");
        compare(Text.plainText(42), "42");
    }

    function test_decodeEntities() {
        compare(Text.decodeEntities("A &amp; B &lt; C &#233; &#x27; &quot;ok&quot;"),
                "A & B < C é ' \"ok\"");
        // Single-pass: double-encoded entities are not decoded twice.
        compare(Text.decodeEntities("&amp;lt;script&amp;gt;"), "&lt;script&gt;");
        compare(Text.decodeEntities("&#x110000;"), "&#x110000;");
        compare(Text.decodeEntities(null), "");
        compare(Text.decodeEntities(undefined), "");
    }
}
