require 'test/unit'
require 'fox16'
require 'testcase'

class TC_FXFileDict < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
    @dict = FXFileDict.new(app)
  end

  def test_new_without_settings_uses_registry
    assert_kind_of FXSettings, @dict.settings
  end

  def test_iconPath
    @dict.iconPath = "/tmp"
    assert_equal "/tmp", @dict.iconPath
  end

  def test_iconDict
    assert_kind_of FXIconDict, @dict.iconDict
  end

  def test_marked
    @dict.replace("txt", "ed;Text")
    assert_boolean @dict.marked?(@dict.first)
  end
end
