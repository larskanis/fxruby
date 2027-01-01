require 'test/unit'
require 'fox16'
require 'testcase'

class TC_FXStatusBar < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
    @bar = FXStatusBar.new(mainWindow, LAYOUT_SIDE_BOTTOM | STATUSBAR_WITH_DRAGCORNER)
  end

  # The status line and drag corner are created and destroyed by libfox.
  # Their Ruby objects must not refer to freed memory afterwards.
  def test_children_released_with_statusbar
    line = @bar.statusLine
    corner = @bar.dragCorner
    line.text = "text"
    assert_equal("text", line.text)
    assert_kind_of(FXDragCorner, corner)

    mainWindow.removeChild(@bar)

    assert_raise_kind_of(RuntimeError) { line.text }
    assert_raise_kind_of(RuntimeError) { corner.width }
  end

  def test_gc_after_statusbar_destroyed
    assert_clean_exit(<<~EOT)
      bar = FXStatusBar.new(win, LAYOUT_SIDE_BOTTOM | STATUSBAR_WITH_DRAGCORNER)
      line = bar.statusLine
      corner = bar.dragCorner
      win.removeChild(bar)
      GC.start
    EOT
  end
end
