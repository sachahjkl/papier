package papier

import "core:testing"
import "gt:platform"

// The shortcut hides only the window the person is in; a window shown behind another comes to the front.
@(test)
the_shortcut_hides_only_the_window_in_front :: proc(t: ^testing.T) {
	testing.expect_value(t, toggle_act(shown = false, focused = false), Toggle_Act.Show)
	testing.expect_value(t, toggle_act(shown = false, focused = true), Toggle_Act.Show)
	testing.expect_value(t, toggle_act(shown = true, focused = false), Toggle_Act.Raise)
	testing.expect_value(t, toggle_act(shown = true, focused = true), Toggle_Act.Hide)
}

// The tray menu offers only Show and Quit, with no destructive clear entry that an accidental click could trigger.
@(test)
the_tray_menu_has_no_destructive_action :: proc(t: ^testing.T) {
	items := tray_menu_items()
	testing.expect_value(t, len(items), 3)
	testing.expect_value(t, items[0].kind, platform.Tray_Item_Kind.Item)
	testing.expect_value(t, Tray_Item(items[0].id), Tray_Item.Show)
	testing.expect(t, items[0].default, "Show is the default item")
	testing.expect_value(t, items[1].kind, platform.Tray_Item_Kind.Separator)
	testing.expect_value(t, items[2].kind, platform.Tray_Item_Kind.Item)
	testing.expect_value(t, Tray_Item(items[2].id), Tray_Item.Quit)
}
