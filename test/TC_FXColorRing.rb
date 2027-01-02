require 'test/unit'
require 'fox16'
require 'testcase'

class TC_FXColorRing < Fox::TestCase
  include Fox

  def setup
    super(self.class.name)
    @ring = FXColorRing.new(mainWindow, :opts => LAYOUT_FIX_WIDTH|LAYOUT_FIX_HEIGHT, :width => 100, :height => 100)
  end

  # This used to abort the process, since the image of the ring wasn't created
  def test_show
    app.create
    mainWindow.show
    app.addTimeout(100) { app.stop }
    app.run
    assert_true @ring.shown?
  end

  def test_hue_sat_val
    @ring.setHueSatVal(120.0, 0.5, 0.25)
    assert_equal [120.0, 0.5, 0.25], [@ring.hue, @ring.sat, @ring.val]
  end
end
