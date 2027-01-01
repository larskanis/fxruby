require 'test/unit'
require 'fox16'
require 'testcase'

class TC_FXTIFIcon < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
  end

  def test_supported?
    assert_boolean FXTIFIcon.supported?
  end
end
