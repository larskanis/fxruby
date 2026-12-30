require 'test/unit'
require 'testcase'

require 'fox16'
require 'fileutils'

class TC_FXDCPrint < Fox::TestCase
  include Fox

private
  def printJob
    job = FXPrinter.new
    job.name = "output.ps"
    job.firstpage = 1
    job.lastpage = 1
    job.currentpage = 1
    job.frompage = 1
    job.topage = 1
    job.mediasize = MEDIA_A4
    job.mediawidth = 595.0  # 210 mm / 25.4 mm per inch * 72 points per inch, rounded
    job.mediaheight = 842.0 # 297 mm / 25.4 mm per inch * 72 points per inch, rounded
    job.leftmargin = 72.0
    job.rightmargin = 72.0
    job.topmargin = 72.0
    job.bottommargin = 72.0
    job.numcopies = 1
    job.flags = PRINT_DEST_FILE
    job
  end

  def hexdump(ios)
    count = 0
    ios.each_byte do |byte|
      print sprintf("%02x ", byte)
      count = count + 1
      if count%8 == 0
        print "\n"
      end
    end
  end

  # Convert DOS line endings (CR+LF) to Unix (LF)
  def crlf_to_lf(text)
    text.gsub(/\x0d\x0a/, "\x0a")
  end

  def assert_same_file_contents(expected, actual)
    expected_contents, actual_contents = nil, nil
    File.open(expected, 'rb') { |f| expected_contents = crlf_to_lf(f.read) }
    File.open(actual, 'rb')   { |f| actual_contents = crlf_to_lf(f.read) }
    assert_equal(expected_contents, actual_contents)
  end

public
  def setup
    if FXApp.instance.nil?
      @app = FXApp.new('TC_FXDCPrint', 'FXRuby')
      @app.init([])
    else
      @app = FXApp.instance
    end
    @dc = FXDCPrint.new(@app)
  end

  def test_beginPrint
    @dc.beginPrint(printJob)
    @dc.endPrint
    assert_same_file_contents(File.join(File.dirname(__FILE__), "blankpage.ps"), printJob.name)
  end

  def test_beginPrint_with_block
    @dc.beginPrint(printJob) do |theDC|
      assert_same(@dc, theDC)
    end
    assert_same_file_contents(File.join(File.dirname(__FILE__), "blankpage.ps"), printJob.name)
  end

  def test_beginPage
    @dc.beginPrint(printJob)
    @dc.beginPage(1)
    @dc.drawText(100, 100, "Howdy!")
    @dc.endPage
    @dc.endPrint
#   assert_same_file_contents("howdypage.ps", printJob.name)
  end

  def test_beginPage_with_block
    @dc.beginPrint(printJob) do |theDC|
      assert_same(@dc, theDC)
      theDC.beginPage(1) do |xDC|
        assert_same(theDC, xDC)
        xDC.drawText(100, 100, "Howdy!")
      end
    end
#   assert_same_file_contents("howdypage.ps", printJob.name)
  end

  def test_beginPrint_returns_block_result
    assert_equal(:result, @dc.beginPrint(printJob) { :result })
  end

  def test_beginPrint_fails
    job = printJob
    job.name = "not-existing-dir/output.ps"
    assert_equal(false, @dc.beginPrint(job))
    assert_equal(false, @dc.beginPrint(job) { flunk("block must not be called") })
  end

  # Code to define a print job in a dedicated process
  def print_code(code)
    <<~EOT
      job = FXPrinter.new
      job.name = "output.ps"
      job.firstpage = job.lastpage = job.currentpage = job.frompage = job.topage = 1
      job.mediasize = MEDIA_A4
      job.mediawidth = 595.0  # 210 mm / 25.4 mm per inch * 72 points per inch, rounded
      job.mediaheight = 842.0 # 297 mm / 25.4 mm per inch * 72 points per inch, rounded
      job.numcopies = 1
      job.flags = PRINT_DEST_FILE
      #{code}
    EOT
  end

  def test_warning_if_not_ended
    code = "3.times { FXDCPrint.new(app).beginPrint(job) }"
    warning = /^-e:\d+: warning: FXDCPrint was not ended/

    out = assert_clean_exit(print_code(code))
    assert_equal(1, out.scan(warning).size, out)
    out = assert_clean_exit(print_code(code + "; GC.start"))
    assert_equal(1, out.scan(warning).size, out)
    out = assert_clean_exit(print_code("$VERBOSE = nil; " + code))
    assert_no_match(warning, out)
  end

  def test_no_warning_if_ended
    out = assert_clean_exit(print_code(<<~EOT))
      FXDCPrint.new(app)
      FXDCPrint.new(app).beginPrint(job) { |dc| dc.beginPage(1) { dc.drawPoint(1, 1) } }
      FXDCPrint.new(app).tap { |dc| dc.beginPrint(job) }.endPrint
      begin
        FXDCPrint.new(app).beginPrint(job) { raise "error" }
      rescue RuntimeError
      end
      job.name = "not-existing-dir/output.ps"
      FXDCPrint.new(app).beginPrint(job)
      FXDCPrint.new(app).beginPrint(job) { }
      GC.start
    EOT
    assert_no_match(/warning: FXDCPrint/, out)
  end

  def teardown
    if File.exist?("output.ps")
      FileUtils.rm_f("output.ps")
    end
  end
end
