require 'test/unit'
require 'fox16'
require 'testcase'

class TC_FXTriStateButton < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
    @button = FXTriStateButton.new(mainWindow, "a", "b", "c")
  end

  def test_maybeText
    assert_equal "c", @button.maybeText
    @button.maybeText = "d"
    assert_equal "d", @button.maybeText
  end

  def test_maybeHelpText
    @button.maybeHelpText = "help"
    assert_equal "help", @button.maybeHelpText
  end

  def test_maybeTipText
    @button.maybeTipText = "tip"
    assert_equal "tip", @button.maybeTipText
  end

  def test_maybeIcon
    icon = FXIcon.new(app)
    @button.maybeIcon = icon
    assert_same icon, @button.maybeIcon
  end
end
