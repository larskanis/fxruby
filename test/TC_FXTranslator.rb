require 'test/unit'
require 'fox16'
require 'testcase'

class TC_FXTranslator < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
  end

  def test_app
    assert_same app, FXTranslator.new(app).app
  end
end
