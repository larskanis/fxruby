require 'test/unit'
require 'testcase'
require 'fox16'
require 'open3'
require 'rbconfig'

class TC_FXDCWindow < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
    app.create
    mainWindow.create
  end

  def test_new
    dc = FXDCWindow.new(mainWindow)
    dc.drawPoint(0, 0)
    dc.end
  end

  def test_new_with_block
    FXDCWindow.new(mainWindow) do |dc|
      dc.drawPoint(0, 0)
    end
  end

  def test_end_twice
    dc = FXDCWindow.new(mainWindow)
    dc.end
    dc.end
  end

  def test_begin_again
    dc = FXDCWindow.new(mainWindow)
    dc.begin(mainWindow)
    dc.drawPoint(0, 0)
    dc.end
    dc.begin(mainWindow)
    dc.drawPoint(0, 0)
    dc.end
  end

  # Memory errors often show up when the process exits, so that each of these tests
  # runs in a dedicated process.
  def assert_clean_exit(code)
    script = <<~EOT
      require 'fox16'
      include Fox
      app = FXApp.new('TC_FXDCWindow', 'FXRuby')
      win = FXMainWindow.new(app, 'TC_FXDCWindow', width: 100, height: 100)
      app.create
      #{code}
      puts "finished"
    EOT
    libs = $LOAD_PATH.flat_map { |path| ["-I", path] }
    out, status = Open3.capture2e(RbConfig.ruby, *libs, "-e", script)
    assert(status.success?, "process failed with #{status}:\n#{out}")
    assert_match(/^finished$/, out)
    assert_no_match(/X Error|\[BUG\]|FXASSERT/, out)
  end

  def test_exit_with_open_dcs
    assert_clean_exit(<<~EOT)
      dcs = 50.times.map do
        FXDCWindow.new(win).tap { |dc| dc.font = app.normalFont; dc.drawText(5, 20, "x") }
      end
    EOT
  end

  def test_exit_with_garbage_dcs
    assert_clean_exit(<<~EOT)
      50.times do
        dc = FXDCWindow.new(win)
        dc.font = app.normalFont
        dc.drawText(5, 20, "x")
      end
      GC.start
    EOT
  end

  def test_open_dc_on_collected_image
    assert_clean_exit(<<~EOT)
      50.times do
        img = FXImage.new(app, nil, 0, 20, 20)
        img.create
        dc = FXDCWindow.new(img)
        dc.font = app.normalFont
        dc.drawText(1, 9, "x")
      end
      img = nil
      GC.start
      FXDCWindow.new(win) { |dc| dc.drawPoint(1, 1) }
    EOT
  end

  def test_open_dc_on_deleted_child_window
    assert_clean_exit(<<~EOT)
      frame = FXVerticalFrame.new(win)
      canvas = FXCanvas.new(frame, width: 20, height: 20)
      frame.create
      dc = FXDCWindow.new(canvas)
      dc.drawPoint(1, 1)
      win.removeChild(frame)
      dc.end
      GC.start
    EOT
  end

  def test_open_dcs_are_released
    # Open DCs allocate limited resources and must be released without an explicit GC run
    assert_clean_exit(<<~EOT)
      5000.times { FXDCWindow.new(win).drawPoint(1, 1) }
      count = ObjectSpace.each_object(FXDCWindow).count
      raise "too many open DCs: \#{count}" if count > 500
    EOT
  end

  def test_dc_keeps_drawable_and_font
    assert_clean_exit(<<~EOT)
      def make_dc(app)
        img = FXImage.new(app, nil, 0, 20, 20)
        img.create
        dc = FXDCWindow.new(img)
        dc.font = FXFont.new(app, "helvetica", 9).tap(&:create)
        dc
      end
      dcs = 20.times.map { make_dc(app) }
      GC.start
      images = ObjectSpace.each_object(FXImage).count
      raise "drawables were collected: \#{images}" if images < 20
      dcs.each { |dc| dc.drawText(1, 9, "x") }
      dcs.each(&:end)
    EOT
  end

  def test_gc_does_not_change_dc_in_use
    assert_clean_exit(<<~EOT)
      img = FXImage.new(app, nil, IMAGE_OWNED, 20, 20)
      img.create
      50.times { FXDCWindow.new(win).foreground = FXRGB(0, 0, 255) }
      FXDCWindow.new(img) do |dc|
        dc.foreground = FXRGB(255, 0, 0)
        GC.start
        dc.fillRectangle(0, 0, 20, 20)
        color = dc.readPixel(5, 5) & 0xffffff
        raise "wrong color \#{color.to_s(16)}" unless color == (FXRGB(255, 0, 0) & 0xffffff)
      end
    EOT
  end
end
