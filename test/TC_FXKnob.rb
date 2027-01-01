require 'test/unit'
require 'fox16'
require 'testcase'

class TC_FXKnob < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
    @knob = FXKnob.new(mainWindow)
  end

  def test_range
    @knob.range = 10..20
    assert_equal 10..20, @knob.range
  end

  def test_value
    @knob.range = 10..20
    @knob.value = 15
    assert_equal 15, @knob.value
  end

  def test_limits
    @knob.setLimits(40, 300)
    assert_equal [40, 300], @knob.getLimits
  end
end
