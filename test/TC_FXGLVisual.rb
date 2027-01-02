require 'test/unit'
require 'fox16'
require 'testcase'

class TC_FXGLVisual < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
  end

  def test_accumAlphaSize
    visual = FXGLVisual.new(app, VISUAL_DEFAULT)
    visual.accumAlphaSize = 4
    assert_equal 4, visual.accumAlphaSize
  end
end
