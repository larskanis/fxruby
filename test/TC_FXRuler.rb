require 'test/unit'
require 'fox16'
require 'testcase'

class TC_FXRuler < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
    @ruler = FXRuler.new(mainWindow)
  end

  def test_position
    @ruler.position = -5
    assert_equal(-5, @ruler.position)
  end

  def test_position_with_arguments_moves_and_resizes
    @ruler.position(1, 2, 30, 40)
    assert_equal([1, 2, 30, 40], [@ruler.x, @ruler.y, @ruler.width, @ruler.height])
  end

  def test_layout
    mainWindow.resize(200, 100)
    mainWindow.layout
    assert_operator(@ruler.width, :>, 1)
  end
end
