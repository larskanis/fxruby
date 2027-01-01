require 'test/unit'
require 'testcase'
require 'fox16'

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

  def test_warning_if_not_ended
    code = "3.times { FXDCWindow.new(win).drawPoint(1, 1) }"
    warning = /^-e:\d+: warning: FXDCWindow was not ended/

    out = assert_clean_exit(code)
    assert_equal(1, out.scan(warning).size, out)
    out = assert_clean_exit(code + "; GC.start")
    assert_equal(1, out.scan(warning).size, out)
    out = assert_clean_exit("$VERBOSE = nil; " + code)
    assert_no_match(warning, out)
  end

  def test_no_warning_if_ended
    out = assert_clean_exit(<<~EOT)
      3.times { FXDCWindow.new(win) { |dc| dc.drawPoint(1, 1) } }
      3.times { FXDCWindow.new(win).end }
      begin
        FXDCWindow.new(win) { |dc| raise "error" }
      rescue RuntimeError
      end
      GC.start
      FXDCWindow.new(win) { |dc| dc.drawPoint(1, 1) }
    EOT
    assert_no_match(/warning: FXDCWindow/, out)
  end

  def test_fillEllipse
    img = FXImage.new(app, nil, IMAGE_KEEP|IMAGE_OWNED, 20, 20)
    img.create
    FXDCWindow.new(img) do |dc|
      dc.foreground = FXRGB(0, 0, 0)
      dc.fillRectangle(0, 0, 20, 20)
      dc.foreground = FXRGB(255, 255, 255)
      dc.fillEllipse(0, 0, 20, 20)
    end
    img.restore
    assert_equal FXRGB(255, 255, 255), img.getPixel(10, 10)
    assert_equal FXRGB(0, 0, 0), img.getPixel(0, 0)
  end
end
