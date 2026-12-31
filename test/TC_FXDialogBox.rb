require 'test/unit'
require 'testcase'
require 'fox16'

class TC_FXDialogBox < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
  end

  def test_nil_app_raises_argument_error
    err = assert_raise do
      FXDialogBox.new(nil, "title")
    end
    assert_match(/NULL pointer/, err.to_s)
  end

  # The icon is shown by a label created by libfox, so that only the dialog can mark it
  def test_icon_is_kept_by_gc
    {
      FXInputDialog => proc { |icon| FXInputDialog.new(mainWindow, "title", "label", icon) },
      FXChoiceBox => proc { |icon| FXChoiceBox.new(mainWindow, "title", "text", icon, ["a", "b"]) },
      FXReplaceDialog => proc { |icon| FXReplaceDialog.new(mainWindow, "title", icon) },
      FXSearchDialog => proc { |icon| FXSearchDialog.new(mainWindow, "title", icon) },
    }.each do |klass, creator|
      icons = ObjectSpace::WeakMap.new
      dialogs = Array.new(20) do |i|
        icon = FXIcon.new(app, nil, 0, 0, 8, 8)
        icons[i] = icon
        creator.call(icon)
      end
      GC.start

      assert_equal(dialogs.size, icons.size, klass.name)
    end
  end
end
