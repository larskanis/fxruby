require 'test/unit'
require 'fox16'
require 'testcase'

class TC_FXBitmap < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
  end

  def test_options
    bitmap = FXBitmap.new(app, nil, 0, 8, 8)
    bitmap.options = BITMAP_KEEP
    assert_equal BITMAP_KEEP, bitmap.options
  end

  def test_data
    assert_nil FXBitmap.new(app, nil, 0, 8, 8).data
  end
end
