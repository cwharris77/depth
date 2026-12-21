import importlib.util
import pathlib
import unittest

spec = importlib.util.spec_from_file_location(
    'select_ui_tests', pathlib.Path(__file__).with_name('select-ui-tests.py'))
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

SOURCE = '''import XCTest

final class SampleUITests: XCTestCase {
    // about the first test
    func testFirst() {
        tap()
    }

    @MainActor func testSecond() throws {
        tap()
    }

    private func tap() {
    }
}
'''


class SelectTests(unittest.TestCase):
    def test_change_inside_a_method_selects_it(self):
        self.assertEqual(module.select(SOURCE, {6}), {'DepthUITests/SampleUITests/testFirst'})

    def test_comments_and_blank_lines_outside_methods_select_nothing(self):
        self.assertEqual(module.select(SOURCE, {4, 8}), set())

    def test_helper_change_selects_the_class(self):
        self.assertEqual(module.select(SOURCE, {13}), {'DepthUITests/SampleUITests'})

    def test_capture_tooling_is_never_selected(self):
        source = SOURCE.replace('SampleUITests', 'AppStoreScreenshotsUITests')
        self.assertEqual(module.select(source, {6}), set())

    def test_deletion_hunks_count(self):
        self.assertEqual(module.changed_lines('@@ -5,2 +6,0 @@\n@@ -9 +10,2 @@\n'), {6, 10, 11})


if __name__ == '__main__':
    unittest.main()
