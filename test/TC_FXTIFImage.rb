require 'test/unit'
require 'fox16'
require 'testcase'

class TC_FXTIFImage < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
  end

  def test_supported?
    assert_boolean FXTIFImage.supported?
  end
end
