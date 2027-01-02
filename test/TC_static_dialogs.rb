require 'test/unit'
require 'testcase'
require 'fox16'

# Static functions like FXMessageBox.question run a modal dialog located on the C stack.
# Exceptions in message handlers must close this dialog instead of leaving it in the window tree.
class TC_static_dialogs < Fox::TestCase
  include Fox

  DIALOGS = [
    "FXMessageBox.error(owner, MBOX_OK, 'title', 'message')",
    "FXMessageBox.warning(owner, MBOX_OK, 'title', 'message')",
    "FXMessageBox.question(owner, MBOX_YES_NO, 'title', 'message')",
    "FXMessageBox.information(owner, MBOX_OK, 'title', 'message')",
    "FXInputDialog.getString('a', owner, 'title', 'label')",
    "FXInputDialog.getInteger(1, owner, 'title', 'label')",
    "FXInputDialog.getReal(1.0, owner, 'title', 'label')",
    "FXChoiceBox.ask(owner, 0, 'title', 'text', nil, ['a', 'b'])",
  ]
  WINDOW_DIALOGS = [
    "FXFileDialog.getOpenFilename(owner, 'title', '.')",
    "FXFileDialog.getOpenFilenames(owner, 'title', '.')",
    "FXFileDialog.getSaveFilename(owner, 'title', '.')",
    "FXFileDialog.getOpenDirectory(owner, 'title', '.')",
    "FXDirDialog.getOpenDirectory(owner, 'title', '.')",
  ]

  def assert_closed_by_exception(owner, dialogs)
    assert_clean_exit(<<~EOT)
      owner = #{owner}
      root = app.rootWindow
      #{dialogs.inspect}.each do |call|
        children = root.numChildren
        app.addTimeout(10) { raise IndexError, call }
        begin
          eval(call)
          abort call + ': no exception'
        rescue IndexError => err
          abort call + ': wrong exception' unless err.message == call
        end
        abort call + ': dialog still exists' unless root.numChildren == children
        abort call + ': still modal' if app.modalWindow
      end
      GC.start
    EOT
  end

  def test_exception_with_window_as_owner
    assert_closed_by_exception("win", DIALOGS + WINDOW_DIALOGS)
  end

  def test_exception_with_app_as_owner
    assert_closed_by_exception("app", DIALOGS)
  end

  def test_uncaught_exception_in_app_run
    script = <<~EOT
      require 'fox16'
      include Fox
      app = FXApp.new('#{self.class.name}', 'FXRuby')
      win = FXMainWindow.new(app, 'main')
      app.create
      app.addTimeout(10) do
        app.addTimeout(10) { raise 'uncaught' }
        FXMessageBox.question(win, MBOX_YES_NO, 'title', 'message')
      end
      app.run
    EOT
    libs = $LOAD_PATH.flat_map { |path| ["-I", path] }
    out, status = Open3.capture2e(RbConfig.ruby, *libs, "-e", script)
    assert_equal(1, status.exitstatus, out)
    assert_match(/uncaught \(RuntimeError\)/, out)
    assert_no_match(/\[BUG\]/, out)
  end

  def test_throw_and_exit
    assert_clean_exit(<<~EOT)
      app.addTimeout(10) { throw :done, 42 }
      res = catch(:done) { FXMessageBox.question(win, MBOX_YES_NO, 'title', 'message'); nil }
      abort "throw failed" unless res == 42
      app.addTimeout(10) { puts "finished"; exit }
      FXMessageBox.question(win, MBOX_YES_NO, 'title', 'message')
      abort "exit failed"
    EOT
  end

  def test_exception_in_nested_dialogs
    assert_clean_exit(<<~EOT)
      log = []
      # The inner exception is rescued, so that the outer dialog stays open until the second one
      app.addTimeout(10) do
        app.addTimeout(10) { raise 'inner' }
        begin
          FXInputDialog.getString('a', win, 'title', 'label')
        rescue => err
          log << err.message
        end
        app.addTimeout(10) { raise 'outer' }
      end
      begin
        FXMessageBox.question(win, MBOX_YES_NO, 'title', 'message')
      rescue => err
        log << err.message
      end
      abort log.inspect unless log == ['inner', 'outer']
    EOT
  end

  def test_result_without_exception
    assert_clean_exit(<<~EOT)
      app.addTimeout(10) { app.stopModal(app.modalWindow, MBOX_CLICKED_NO) }
      res = FXMessageBox.question(win, MBOX_YES_NO, 'title', 'message')
      abort res.inspect unless res == MBOX_CLICKED_NO
    EOT
  end
end
