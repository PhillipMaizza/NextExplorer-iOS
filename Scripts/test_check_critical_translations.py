import importlib.util
import pathlib
import unittest

spec = importlib.util.spec_from_file_location(
    "check_critical", pathlib.Path(__file__).with_name("check-critical-translations.py")
)
check = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check)

ENGLISH = {"trash.delete": "Delete %lld items?"}


class ProblemsTests(unittest.TestCase):
    def found(self, text):
        table = {} if text is None else {"trash.delete": text}
        return [why for _, _, why in check.problems(ENGLISH, {"de": table}, ["trash.delete"])]

    def test_a_good_translation_passes(self):
        self.assertEqual(self.found("%lld Objekte löschen?"), [])

    def test_a_missing_translation_is_reported(self):
        self.assertEqual(self.found(None), ["missing, reads as English"])

    def test_an_untranslated_string_is_reported(self):
        self.assertEqual(self.found("Delete %lld items?"), ["identical to the English"])

    def test_a_dropped_specifier_is_reported(self):
        self.assertEqual(self.found("Objekte löschen?"), ["format specifiers differ from the English"])

    def test_every_listed_key_exists_in_the_catalog(self):
        self.assertEqual(check.main([]), 0)


if __name__ == "__main__":
    unittest.main()
