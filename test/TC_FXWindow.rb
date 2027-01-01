require 'test/unit'
require 'fox16'
require 'testcase'

class TC_FXWindow < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
    @window = FXWindow.new(mainWindow)
  end

  def test_width_accessor
    pos = @window.width
    assert_kind_of(Integer, pos)
    @window.width = pos + 1
    assert_equal(pos + 1, @window.width)
    @window.width = pos + 2.7
    assert_equal(pos + 2, @window.width)
    assert_kind_of(Integer, @window.width)
  end

  def test_width_invalid
    assert_raise(TypeError){ @window.width = nil }
  end

  # On X11 libfox aborts in setFocus, if the window isn't created and an input method is active
  def test_set_focus_before_create
    assert_script_exits_cleanly(<<~EOT)
      require 'fox16'
      include Fox
      ENV["XMODIFIERS"] = "" # Use the input method built into libX11
      app = FXApp.new
      win = FXMainWindow.new(app, "test")
      [
        -> { FXTextField.new(win, 5) },
        -> { FXText.new(win) },
        -> { FXComboBox.new(win, 5).children.grep(FXTextField).first }, # created by libfox
      ].each do |new_field|
        new_field.call.setFocus
        app.create
      end
      puts "finished"
    EOT
  end

  # Child windows must not call methods of their parents, when they are garbage collected
  def test_exit_with_nested_windows
    assert_clean_exit(<<~EOT)
      class MyFrame < FXVerticalFrame
        def recalc; super; end
        def changeFocus(child); super; end
      end
      pane = FXMenuPane.new(win)
      20.times do |i|
        FXMenuCommand.new(pane, "command\tCtl-\#{(65+i).chr}")
        FXMenuCheck.new(pane, "check\tAlt-\#{(65+i).chr}")
        FXMenuRadio.new(pane, "radio\tCtl-Alt-\#{(65+i).chr}")
      end
      fields = 40.times.flat_map do
        frame = MyFrame.new(MyFrame.new(win))
        10.times.map { FXTextField.new(frame, 5) }
      end
      win.create
      fields.each(&:setFocus)
      GC.start
    EOT
  end

  def test_remove_child_calls_recalc
    parent = Class.new(FXVerticalFrame) do
      attr_reader :recalcs
      def recalc
        @recalcs = @recalcs.to_i + 1
        super
      end
    end.new(mainWindow)
    child = FXFrame.new(parent)
    before = parent.recalcs.to_i
    assert_equal(true, parent.removeChild(child))
    assert_operator(parent.recalcs.to_i, :>, before)
    assert_equal(0, parent.numChildren)
  end

  # On Windows menu panes are destroyed together with their owner window and receive SEL_DESTROY.
  # This must not call Ruby code, if the Ruby objects of the panes are freed before the app.
  def test_exit_with_menu_panes_freed_before_app
    # The final GC frees objects in memory order, so place the app behind the panes
    script = <<~EOT
      require 'fox16'
      include Fox
      junk = Array.new(20000){ FXPoint.new }
      app = FXApp.new('#{self.class.name}', 'FXRuby')
      junk = nil
      GC.start
      win = FXMainWindow.new(app, '#{self.class.name}')
      filler = []
      50.times do
        FXMenuCommand.new(FXMenuPane.new(win), "command")
        filler.concat(Array.new(400){ FXPoint.new })
      end
      app.create
      puts "finished"
    EOT
    assert_script_exits_cleanly(script)
  end
end
