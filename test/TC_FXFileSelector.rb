require 'test/unit'
require 'fox16'
require 'testcase'

class TC_FXFileSelector < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
    @selector = FXFileSelector.new(mainWindow)
  end

  def test_matchMode
    @selector.matchMode = FILEMATCH_CASEFOLD
    assert_equal FILEMATCH_CASEFOLD, @selector.matchMode
  end

  def test_filenames
    assert_kind_of Array, @selector.filenames
  end
end
