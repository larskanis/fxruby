require 'test/unit'
require 'fox16'
require 'open3'
require 'rbconfig'

module Fox
  class TestCase < Test::Unit::TestCase
    #
    # Construct an application and main window for this test case's
    # use, based on the supplied application name.
    #
    def setup(*args)
      unless args.empty?
        appName = args[0]
      	if FXApp.instance.nil?
      	  @theApp = FXApp.new(appName, 'FXRuby')
      	  @theApp.init([])
      	else
      	  @theApp = FXApp.instance
      	end
      	@theMainWindow = FXMainWindow.new(@theApp, appName)
      end
    end

    # Return a reference to the application
    def app
      @theApp
    end

    # Return a reference to the main window
    def mainWindow
      @theMainWindow
    end

    # Run the given code in a dedicated process, make sure that it exits cleanly
    # and return its output.
    # This is useful since memory errors often show up when the process exits.
    def assert_clean_exit(code)
      script = <<~EOT
        require 'fox16'
        include Fox
        app = FXApp.new('#{self.class.name}', 'FXRuby')
        win = FXMainWindow.new(app, '#{self.class.name}', width: 100, height: 100)
        app.create
        #{code}
        puts "finished"
      EOT
      assert_script_exits_cleanly(script)
    end

    # Like assert_clean_exit, but the script has to create the app and to print "finished" by itself.
    def assert_script_exits_cleanly(script)
      libs = $LOAD_PATH.flat_map { |path| ["-I", path] }
      out, status = Open3.capture2e(RbConfig.ruby, *libs, "-e", script)
      assert(status.success?, "process failed with #{status}:\n#{out}")
      assert_match(/^finished$/, out)
      assert_no_match(/X Error|\[BUG\]|FXASSERT/, out)
      out
    end

    # Override the base class version of default_test() so that
    # a test case with no tests doesn't trigger an error.
    def default_test; end
  end
end
