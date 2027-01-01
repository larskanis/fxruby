require 'test/unit'
require 'fox16'
require 'testcase'

class TC_FXPNGImage < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
  end

  def test_supported?
    assert_boolean FXPNGImage.supported?
  end
end
