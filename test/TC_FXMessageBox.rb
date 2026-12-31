require 'test/unit'
require 'testcase'
require 'fox16'

class TC_FXMessageBox < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
  end

  def test_nil_app_raises_argument_error
    err = assert_raise{ FXMessageBox.new(nil, "Save?", "Save?", :opts => MBOX_SAVE_CANCEL_DONTSAVE) }
    assert_match(/NULL pointer/, err.to_s)
  end

  def test_construct_with_save_cancel_dontsave
    assert_nothing_raised(RangeError) do
      FXMessageBox.new(mainWindow, "Save?", "Save?", :opts => MBOX_SAVE_CANCEL_DONTSAVE)
    end
  end

  def test_mbox_clicked_dontsave_defined
    assert(Fox.const_defined?(:MBOX_CLICKED_DONTSAVE))
  end

  def test_mbox_clicked_dontsave_equal_to_mbox_clicked_no
    assert_equal(MBOX_CLICKED_NO, MBOX_CLICKED_DONTSAVE)
  end

  # The icon is shown by a label created by libfox, so that only the message box can mark it
  def test_icon_is_kept_by_gc
    icons = ObjectSpace::WeakMap.new
    boxes = Array.new(20) do |i|
      icon = FXIcon.new(app, nil, 0, 0, 8, 8)
      icons[i] = icon
      FXMessageBox.new(app, "title", "message", icon, MBOX_OK)
    end
    GC.start

    assert_equal(boxes.size, icons.size)
  end
end
