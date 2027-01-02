require 'test/unit'
require 'fox16'

class TC_FXExtentd < Test::Unit::TestCase
  include Fox

  def test_lower_always_returns_same_instance
    e = FXExtentd.new(0, 1, 0, 1)
    assert_same e.lower, e.lower
  end

  def test_upper_always_returns_same_instance
    e = FXExtentd.new(0, 1, 0, 1)
    assert_same e.upper, e.upper
  end

  def test_index_always_returns_same_instance
    e = FXExtentd.new(0, 1, 0, 1)
    assert_same e[0], e[0]
  end

  def test_contains
    e = FXExtentd.new(0.0, 1.0, 0.0, 1.0)
    assert_true e.contains?(0.5, 0.5)
    assert_false e.contains?(2.0, 0.5)
    assert_true e.contains?(FXVec2d.new(0.5, 0.5))
    # name of previous versions
    assert_true e.contains(0.5, 0.5)
  end

  def test_include
    e = FXExtentd.new(0.0, 1.0, 0.0, 1.0)
    e.include!(2.0, 3.0)
    assert_true e.contains?(2.0, 3.0)
    # name of previous versions
    e.include(4.0, 4.0)
    assert_true e.contains?(4.0, 4.0)
  end
end
