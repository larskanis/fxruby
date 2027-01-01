require 'test/unit'
require 'fox16'
require 'testcase'

class TC_FXCursor < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
  end

  def test_hotspot
    cursor = FXCursor.new(app, CURSOR_ARROW)
    cursor.hotX = 3
    cursor.hotY = 4
    assert_equal [3, 4], [cursor.hotX, cursor.hotY]
  end
end
