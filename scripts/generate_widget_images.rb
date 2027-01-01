#!/usr/bin/env ruby
#
# Generate the example images of all user visible widgets for the YARD documentation.
#
# Usage:
#   ruby -Ilib scripts/generate_widget_images.rb [FXButton FXList ...]
#
# Each widget is shown in a small window for a moment, is copied from the screen and is
# written to rdoc-sources/images/<class>.png. All images are generated, if no class is given.
# The images are included into the class documentation per
#   ![FXButton](../images/FXButton.png)
#
# It is sufficient to run it after changes to the widgets, since the images are part of the repository.

require 'tmpdir'
require 'fileutils'

# Don't let the FOX registry of the current user influence the look of the widgets
home = Dir.mktmpdir("fxruby-images")
at_exit { FileUtils.rm_rf(home) }
ENV['HOME'] = home
# Use common fonts only, to get similar images on different computers
ENV['FONTCONFIG_FILE'] = File.join(home, "fonts.conf")
File.write(ENV['FONTCONFIG_FILE'], <<~EOT)
  <?xml version="1.0"?>
  <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
  <fontconfig>
    <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
    <selectfont>
      <rejectfont>#{%w[ttf otf ttc pfb pfa t1 pcf.gz].map { |ext| "<glob>*.#{ext}</glob>" }.join}</rejectfont>
      <acceptfont>
        #{%w[DejaVu Liberation NotoSans- NotoSerif- NotoSansMono- Nimbus].map { |font| "<glob>*/#{font}*</glob>" }.join}
      </acceptfont>
    </selectfont>
  </fontconfig>
EOT

require 'fox16'
require 'fox16/calendar'
require 'fox16/glshapes'
require 'fox16/splashscreen'
require 'opengl' # gem opengl-bindings2

GL.load_lib
GLU.load_lib

class WidgetImages
  include Fox

  ROOT = File.expand_path("..", __dir__)
  IMAGE_DIR = File.join(ROOT, "rdoc-sources/images")
  MARGIN = 10

  # Classes without an image
  SKIP = {
    "FXWindow" => "base class",
    "FXComposite" => "base class",
    "FXShell" => "base class",
    "FXTopWindow" => "base class",
    "FXScrollArea" => "base class",
    "FXDockHandler" => "base class",
    "FXRootWindow" => "the whole screen",
    "FXScintilla" => "not part of all builds",
  }

  # A tool tip, which doesn't hide itself when the mouse pointer is elsewhere
  class StickyToolTip < FXToolTip
    include Responder

    def initialize(*args)
      super
      FXMAPFUNC(Fox::SEL_UPDATE, 0, :on_update)
    end

    def on_update(sender, sel, ptr)
      1
    end
  end

  Shot = Struct.new(:name, :width, :height, :toplevel, :block)

  def initialize(app)
    @app = app
    @shots = []
    define_basic_widgets
    define_value_widgets
    define_list_widgets
    define_menu_widgets
    define_layout_widgets
    define_docking_widgets
    define_mdi_widgets
    define_picture_widgets
    define_dialogs
  end

  # Names of all widget classes, which should have an image
  def self.widget_classes
    Fox.constants.grep(/\AFX[A-Z0-9]/).select do |name|
      klass = Fox.const_get(name)
      klass.is_a?(Class) && klass <= FXWindow && klass.name == "Fox::#{name}"
    end.map(&:to_s).sort - SKIP.keys
  end

  def run(names)
    missing = self.class.widget_classes - @shots.map(&:name)
    warn "No image defined for: #{missing.join(", ")}" if missing.any?
    FileUtils.mkdir_p(IMAGE_DIR)

    shots = names.empty? ? @shots : @shots.select { |shot| names.include?(shot.name) }
    unknown = names - shots.map(&:name)
    raise ArgumentError, "unknown widgets: #{unknown.join(", ")}" if unknown.any?
    failed = shots.reject do |shot|
      take(shot)
      true
    rescue StandardError, LoadError => err
      warn "#{shot.name}: #{err.full_message(highlight: false)}"
      false
    end
    abort "Failed: #{failed.map(&:name).join(", ")}" if failed.any?
  end

  private

  # Define an image of a widget, which is created by the block within a window.
  #
  # The block can return a Proc, which is called after the window is visible and which
  # returns popup windows, that are to be shown in addition.
  def widget(name, width: 0, height: 0, &block)
    @shots << Shot.new(name, width, height, false, block)
  end

  # Define an image of a top level window, which is created and returned by the block.
  def toplevel(name, width: 0, height: 0, &block)
    @shots << Shot.new(name, width, height, true, block)
  end

  def take(shot)
    puts shot.name
    $stdout.flush
    @keep = []
    popups = nil
    if shot.toplevel
      @owner = FXMainWindow.new(@app, "FXRuby")
      @owner.create
      win, popups = instance_exec(@owner, &shot.block)
    else
      win = FXMainWindow.new(@app, shot.name, :opts => DECOR_ALL,
        :padLeft => MARGIN, :padRight => MARGIN, :padTop => MARGIN, :padBottom => MARGIN)
      popups = instance_exec(win, &shot.block)
    end
    @app.create
    win.create
    win.resize([shot.width, win.defaultWidth].max, [shot.height, win.defaultHeight].max)
    win.show(PLACEMENT_SCREEN)
    settle
    panes = popups.is_a?(Proc) ? Array(instance_exec(&popups)) : []
    settle
    save(shot.name, [win] + panes, shot.toplevel)
    panes.reverse_each { |pane| pane.popdown if pane.respond_to?(:popdown) }
    win.hide
    settle(50)
    # Owned windows must be deleted before their owner
    @keep.grep(FXShell).reverse_each { |w| w.delete unless w.deleted? }
    win.delete
    @owner.delete if shot.toplevel && !@owner.deleted?
  end

  # Process all events for some time
  def settle(msec=250)
    @app.addTimeout(msec) { @app.stop }
    @app.run
  end

  # Copy the windows from the screen to one image
  def save(name, windows, border)
    areas = windows.map do |w|
      x, y = w.translateCoordinatesTo(@app.rootWindow, 0, 0)
      [w, x, y]
    end
    left = areas.map { |_, x, _| x }.min
    top = areas.map { |_, _, y| y }.min
    width = areas.map { |w, x, _| x + w.width }.max - left
    height = areas.map { |w, _, y| y + w.height }.max - top
    b = border ? 1 : 0

    img = FXPNGImage.new(@app, nil, IMAGE_KEEP|IMAGE_OWNED, width + 2*b, height + 2*b)
    img.create
    FXDCWindow.new(img) do |dc|
      dc.foreground = windows.size > 1 ? FXRGB(255, 255, 255) : FXRGB(90, 90, 90)
      dc.fillRectangle(0, 0, img.width, img.height)
      dc.clipChildren(false)
      areas.each { |w, x, y| dc.drawArea(w, 0, 0, w.width, w.height, x - left + b, y - top + b) }
    end
    img.restore
    FXFileStream.open(File.join(IMAGE_DIR, "#{name}.png"), FXStreamSave) { |stream| img.savePixels(stream) }
  end

  # Show a popup window below (or right of) the given widget
  def popup(pane, widget, side=:below, width: 0)
    x, y = widget.translateCoordinatesTo(@app.rootWindow, 0, 0)
    side == :below ? y += widget.height : x += widget.width
    pane.popup(nil, x, y, [width, pane.defaultWidth].max, pane.defaultHeight)
    pane
  end

  # Show the list of a FXComboBox, FXListBox etc.
  def drop_down(box)
    button = box.children.grep(FXMenuButton).first
    popup(button.menu || button.popup, box, width: box.width)
  end

  def icon(name)
    @keep << (i = FXPNGIcon.new(@app, File.binread(File.join(ROOT, "examples/icons/#{name}.png"))))
    i.create
    i
  end

  def picture(klass=FXPNGImage, factor=3)
    path = File.join(ROOT, "examples/icons/bigpenguin.png")
    @keep << (i = klass.new(@app, File.binread(path), IMAGE_KEEP))
    i.scale(i.width * factor, i.height * factor)
    i.create
    i
  end

  FRUITS = %w[Apple Banana Cherry Grape Orange Pear]

  # A colored area to visualize the layout of containers
  def box(parent, text, color, opts=LAYOUT_FILL)
    label = FXLabel.new(parent, text, :opts => opts|FRAME_SUNKEN|JUSTIFY_CENTER_X|JUSTIFY_CENTER_Y,
      :padLeft => 12, :padRight => 12, :padTop => 8, :padBottom => 8)
    label.backColor = color
    label
  end

  RED = Fox.FXRGB(255, 190, 180)
  GREEN = Fox.FXRGB(190, 235, 180)
  BLUE = Fox.FXRGB(185, 210, 255)
  YELLOW = Fox.FXRGB(255, 240, 170)

  def define_basic_widgets
    widget("FXLabel") do |p|
      FXLabel.new(p, "A label with an icon", icon("penguin"), :opts => ICON_BEFORE_TEXT)
      nil
    end
    widget("FXButton") do |p|
      f = FXHorizontalFrame.new(p, :hSpacing => 10)
      FXButton.new(f, "&OK", :opts => BUTTON_NORMAL|BUTTON_INITIAL|BUTTON_DEFAULT, :padLeft => 20, :padRight => 20)
      FXButton.new(f, " &Open", icon("fileopen"), :opts => BUTTON_NORMAL|ICON_BEFORE_TEXT)
      FXButton.new(f, "Disabled").disable
      nil
    end
    widget("FXCheckButton") do |p|
      FXCheckButton.new(p, "Checked").checkState = TRUE
      FXCheckButton.new(p, "Unchecked")
      FXCheckButton.new(p, "Undetermined").checkState = MAYBE
      nil
    end
    widget("FXRadioButton") do |p|
      FXRadioButton.new(p, "First choice")
      FXRadioButton.new(p, "Second choice").checkState = TRUE
      FXRadioButton.new(p, "Third choice")
      nil
    end
    widget("FXToggleButton") do |p|
      f = FXHorizontalFrame.new(p, :hSpacing => 10)
      FXToggleButton.new(f, "Off", "On", :opts => TOGGLEBUTTON_KEEPSTATE|TOGGLEBUTTON_NORMAL)
      t = FXToggleButton.new(f, "Off", "On", :opts => TOGGLEBUTTON_KEEPSTATE|TOGGLEBUTTON_NORMAL)
      t.state = true
      nil
    end
    widget("FXTriStateButton") do |p|
      f = FXHorizontalFrame.new(p, :hSpacing => 10)
      [FALSE, TRUE, MAYBE].each do |state|
        t = FXTriStateButton.new(f, "No", "Yes", "Maybe", :opts => TOGGLEBUTTON_KEEPSTATE|TOGGLEBUTTON_NORMAL|LAYOUT_FIX_WIDTH, :width => 60)
        t.state = state
      end
      nil
    end
    widget("FXArrowButton") do |p|
      f = FXHorizontalFrame.new(p, :hSpacing => 10)
      [ARROW_UP, ARROW_DOWN, ARROW_LEFT, ARROW_RIGHT].each do |dir|
        FXArrowButton.new(f, :opts => FRAME_RAISED|FRAME_THICK|dir)
      end
      nil
    end
    widget("FXPicker") do |p|
      FXPicker.new(p, "Pick a location", icon("zoom"), :opts => BUTTON_NORMAL|ICON_BEFORE_TEXT)
      nil
    end
    widget("FXFrame") do |p|
      f = FXHorizontalFrame.new(p, :hSpacing => 10)
      [FRAME_LINE, FRAME_SUNKEN, FRAME_RAISED, FRAME_SUNKEN|FRAME_THICK, FRAME_RAISED|FRAME_THICK, FRAME_GROOVE, FRAME_RIDGE].each do |style|
        FXFrame.new(f, style|LAYOUT_FIX_WIDTH|LAYOUT_FIX_HEIGHT, :width => 36, :height => 36)
      end
      nil
    end
    widget("FXTextField") do |p|
      FXTextField.new(p, 24).text = "Editable text"
      FXTextField.new(p, 24, :opts => TEXTFIELD_NORMAL|TEXTFIELD_PASSWD).text = "password"
      nil
    end
    widget("FXText", width: 340, height: 150) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL|FRAME_SUNKEN|FRAME_THICK, :padding => 0)
      t = FXText.new(f, :opts => LAYOUT_FILL|TEXT_WORDWRAP|TEXT_SHOWACTIVE)
      t.text = "FXText is a multiline text widget.\n\nIt supports word wrapping, line numbers and styled text, for instance in red or with a colored background.\n"
      red = FXHiliteStyle.from_text(t)
      red.normalForeColor = FXRGB(200, 0, 0)
      back = FXHiliteStyle.from_text(t)
      back.normalBackColor = FXRGB(255, 240, 130)
      t.styled = true
      t.hiliteStyles = [red, back]
      t.changeStyle(t.text.index("red"), 3, 1)
      t.changeStyle(t.text.index("colored background"), 18, 2)
      t.barColumns = 3
      nil
    end
    widget("FX7Segment") do |p|
      s = FX7Segment.new(p, "12:34", :opts => FRAME_SUNKEN|FRAME_THICK, :padding => 6)
      s.cellWidth = 20
      s.cellHeight = 34
      s.textColor = FXRGB(255, 60, 30)
      s.backColor = FXRGB(0, 0, 0)
      nil
    end
    widget("FXSeparator", width: 220) do |p|
      FXLabel.new(p, "Above")
      FXSeparator.new(p, :opts => SEPARATOR_GROOVE|LAYOUT_FILL_X)
      FXLabel.new(p, "Below")
      nil
    end
    widget("FXHorizontalSeparator", width: 220) do |p|
      FXLabel.new(p, "Above")
      FXHorizontalSeparator.new(p, :opts => SEPARATOR_GROOVE|LAYOUT_FILL_X)
      FXLabel.new(p, "Below")
      nil
    end
    widget("FXVerticalSeparator") do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL, :hSpacing => 10)
      FXLabel.new(f, "Left", :opts => LAYOUT_CENTER_Y)
      FXVerticalSeparator.new(f, :opts => SEPARATOR_GROOVE|LAYOUT_FILL_Y)
      FXLabel.new(f, "Right\nside")
      nil
    end
    widget("FXToolTip") do |p|
      b = FXButton.new(p, "&Save", icon("filesave"), :opts => BUTTON_NORMAL|ICON_BEFORE_TEXT)
      proc do
        tip = StickyToolTip.new(@app, TOOLTIP_PERMANENT)
        tip.text = "Save the document"
        tip.create
        x, y = b.translateCoordinatesTo(@app.rootWindow, 25, b.height + 4)
        tip.position(x, y, tip.defaultWidth, tip.defaultHeight)
        tip.show
        tip.raiseWindow
        @keep << tip
        tip
      end
    end
  end

  def define_value_widgets
    widget("FXSlider", width: 240) do |p|
      s = FXSlider.new(p, :opts => SLIDER_HORIZONTAL|SLIDER_TICKS_BOTTOM|SLIDER_ARROW_DOWN|LAYOUT_FILL_X)
      s.range = 0..100
      s.tickDelta = 10
      s.value = 40
      nil
    end
    widget("FXRealSlider", width: 240) do |p|
      s = FXRealSlider.new(p, :opts => REALSLIDER_HORIZONTAL|REALSLIDER_TICKS_BOTTOM|REALSLIDER_ARROW_DOWN|LAYOUT_FILL_X)
      s.setRange(0.0, 1.0)
      s.tickDelta = 0.1
      s.value = 0.65
      nil
    end
    widget("FXSpinner") do |p|
      s = FXSpinner.new(p, 8, :opts => SPIN_NORMAL|FRAME_SUNKEN|FRAME_THICK)
      s.range = 0..100
      s.value = 42
      nil
    end
    widget("FXRealSpinner") do |p|
      s = FXRealSpinner.new(p, 8, :opts => REALSPIN_NORMAL|FRAME_SUNKEN|FRAME_THICK)
      s.range = 0.0..10.0
      s.setIncrement(0.25)
      s.value = 3.25
      nil
    end
    widget("FXDial") do |p|
      f = FXHorizontalFrame.new(p, :hSpacing => 20)
      [DIAL_HORIZONTAL|LAYOUT_CENTER_Y, DIAL_VERTICAL].each do |dir|
        vert = dir & DIAL_HORIZONTAL == 0
        d = FXDial.new(f, :opts => dir|DIAL_HAS_NOTCH|FRAME_RAISED|FRAME_THICK|LAYOUT_FIX_WIDTH|LAYOUT_FIX_HEIGHT,
          :width => vert ? 24 : 130, :height => vert ? 90 : 24)
        d.range = 0..360
        d.value = 30
      end
      nil
    end
    widget("FXKnob") do |p|
      k = FXKnob.new(p, :opts => KNOB_NORMAL|KNOB_TICKS|LAYOUT_FIX_WIDTH|LAYOUT_FIX_HEIGHT, :width => 90, :height => 90)
      k.range = 0..100
      k.tickDelta = 10
      k.value = 65
      nil
    end
    widget("FXProgressBar", width: 260) do |p|
      b = FXProgressBar.new(p, :opts => PROGRESSBAR_NORMAL|PROGRESSBAR_PERCENTAGE|FRAME_SUNKEN|FRAME_THICK|LAYOUT_FILL_X)
      b.total = 100
      b.progress = 60
      nil
    end
    widget("FXScrollBar", width: 240) do |p|
      s = FXScrollBar.new(p, :opts => SCROLLBAR_HORIZONTAL|LAYOUT_FILL_X)
      s.range = 100
      s.page = 30
      s.position = 25
      nil
    end
    widget("FXRuler", width: 360) do |p|
      r = FXRuler.new(p, :opts => RULER_HORIZONTAL|RULER_NUMBERS|RULER_TICKS_TOP|RULER_ARROW|RULER_MARKERS|FRAME_SUNKEN|LAYOUT_FILL_X)
      r.documentSize = 330
      r.edgeSpacing = 4
      r.value = 90
      nil
    end
    widget("FXCalendar") do |p|
      FXCalendar.new(p, Time.local(2027, 1, 15))
      nil
    end
    widget("FXColorWell") do |p|
      f = FXHorizontalFrame.new(p, :hSpacing => 10)
      [FXRGB(220, 50, 40), FXRGB(60, 160, 70), FXRGB(50, 90, 200), FXRGBA(50, 90, 200, 100)].each do |color|
        FXColorWell.new(f, color, :opts => COLORWELL_NORMAL|LAYOUT_FIX_WIDTH|LAYOUT_FIX_HEIGHT, :width => 50, :height => 30)
      end
      nil
    end
    widget("FXColorBar") do |p|
      c = FXColorBar.new(p, :opts => FRAME_SUNKEN|FRAME_THICK|COLORBAR_VERTICAL|LAYOUT_FIX_WIDTH|LAYOUT_FIX_HEIGHT, :width => 30, :height => 150)
      c.hue = 210.0
      c.sat = 0.9
      c.val = 0.7
      nil
    end
    widget("FXColorWheel") do |p|
      c = FXColorWheel.new(p, :opts => FRAME_SUNKEN|FRAME_THICK|LAYOUT_FIX_WIDTH|LAYOUT_FIX_HEIGHT, :width => 150, :height => 150)
      c.hue = 210.0
      c.sat = 0.6
      nil
    end
    widget("FXColorRing") do |p|
      c = FXColorRing.new(p, :opts => FRAME_SUNKEN|FRAME_THICK|LAYOUT_FIX_WIDTH|LAYOUT_FIX_HEIGHT, :width => 180, :height => 180)
      c.hue = 210.0
      c.sat = 0.6
      c.val = 0.8
      nil
    end
    widget("FXColorSelector", width: 420) do |p|
      c = FXColorSelector.new(p, :opts => LAYOUT_FILL)
      c.rgba = FXRGB(70, 130, 200)
      nil
    end
    widget("FXGradientBar", width: 300) do |p|
      g = FXGradientBar.new(p, :opts => GRADIENTBAR_HORIZONTAL|GRADIENTBAR_CONTROLS_BOTTOM|FRAME_SUNKEN|FRAME_THICK|LAYOUT_FILL_X|LAYOUT_FIX_HEIGHT, :height => 50)
      g.mergeSegments(0, g.numSegments - 1)
      g.splitSegments(0, 0)
      g.setSegmentLowerColor(0, FXRGB(200, 30, 30))
      g.setSegmentUpperColor(0, FXRGB(250, 220, 60))
      g.setSegmentLowerColor(1, FXRGB(250, 220, 60))
      g.setSegmentUpperColor(1, FXRGB(40, 90, 200))
      nil
    end
  end

  def define_list_widgets
    widget("FXList", width: 200, height: 140) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL|FRAME_SUNKEN|FRAME_THICK, :padding => 0)
      l = FXList.new(f, :opts => LIST_BROWSESELECT|LAYOUT_FILL)
      FRUITS.each { |t| l.appendItem(t) }
      l.currentItem = 2
      l.selectItem(2)
      nil
    end
    widget("FXColorList", width: 200, height: 140) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL|FRAME_SUNKEN|FRAME_THICK, :padding => 0)
      l = FXColorList.new(f, :opts => LIST_BROWSESELECT|LAYOUT_FILL)
      {"Red" => FXRGB(220, 40, 40), "Green" => FXRGB(50, 160, 60), "Blue" => FXRGB(50, 80, 210), "Yellow" => FXRGB(250, 220, 50), "White" => FXRGB(255, 255, 255)}.each do |t, c|
        l.appendItem(t, c)
      end
      l.selectItem(1)
      nil
    end
    widget("FXIconList", width: 380, height: 150) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL|FRAME_SUNKEN|FRAME_THICK, :padding => 0)
      l = FXIconList.new(f, :opts => ICONLIST_DETAILED|ICONLIST_BROWSESELECT|LAYOUT_FILL)
      l.appendHeader("Name", nil, 130)
      l.appendHeader("Type", nil, 110)
      l.appendHeader("Size", nil, 80)
      folder, doc = icon("minifolder"), icon("minidoc")
      l.appendItem("examples\tFolder\t", folder, folder)
      l.appendItem("lib\tFolder\t", folder, folder)
      l.appendItem("History.md\tMarkdown\t62 kB", doc, doc)
      l.appendItem("README.md\tMarkdown\t7 kB", doc, doc)
      l.selectItem(2)
      nil
    end
    widget("FXTreeList", width: 220, height: 180) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL|FRAME_SUNKEN|FRAME_THICK, :padding => 0)
      t = FXTreeList.new(f, :opts => TREELIST_BROWSESELECT|TREELIST_SHOWS_LINES|TREELIST_SHOWS_BOXES|TREELIST_ROOT_BOXES|LAYOUT_FILL)
      fill_tree(t)
      nil
    end
    widget("FXFoldingList", width: 340, height: 195) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL|FRAME_SUNKEN|FRAME_THICK, :padding => 0)
      t = FXFoldingList.new(f, :opts => FOLDINGLIST_BROWSESELECT|FOLDINGLIST_SHOWS_LINES|FOLDINGLIST_SHOWS_BOXES|FOLDINGLIST_ROOT_BOXES|LAYOUT_FILL)
      t.appendHeader("Name", nil, 180)
      t.appendHeader("Color", nil, 100)
      fruits = t.appendItem(nil, "Fruits\t")
      t.appendItem(fruits, "Apple\tred")
      t.appendItem(fruits, "Banana\tyellow")
      vegetables = t.appendItem(nil, "Vegetables\t")
      t.appendItem(vegetables, "Carrot\torange")
      t.appendItem(vegetables, "Spinach\tgreen")
      t.expandTree(fruits)
      t.expandTree(vegetables)
      nil
    end
    widget("FXTable", width: 360, height: 150) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL|FRAME_SUNKEN|FRAME_THICK, :padding => 0)
      t = FXTable.new(f, :opts => LAYOUT_FILL|TABLE_COL_SIZABLE)
      t.setTableSize(4, 3)
      t.rowHeaderWidth = 30
      %w[Product Price Amount].each_with_index { |h, i| t.setColumnText(i, h) }
      [["Apple", "1.20", "12"], ["Banana", "0.80", "30"], ["Cherry", "4.50", "5"], ["Pear", "1.60", "8"]].each_with_index do |row, r|
        t.setRowText(r, (r + 1).to_s)
        row.each_with_index { |v, c| t.setItemText(r, c, v) }
      end
      t.setCurrentItem(1, 1)
      t.selectRange(1, 1, 0, 2)
      nil
    end
    widget("FXHeader", width: 320) do |p|
      h = FXHeader.new(p, :opts => HEADER_HORIZONTAL|HEADER_BUTTON|HEADER_RESIZE|FRAME_RAISED|FRAME_THICK|LAYOUT_FILL_X)
      h.appendItem("Name", nil, 120)
      h.appendItem("Size", nil, 80)
      h.appendItem("Modified", nil, 100)
      h.setArrowDir(0, TRUE)
      nil
    end
    widget("FXComboBox") do |p|
      c = FXComboBox.new(p, 18, :opts => COMBOBOX_STATIC|FRAME_SUNKEN|FRAME_THICK)
      FRUITS.each { |t| c.appendItem(t) }
      c.numVisible = FRUITS.size
      c.currentItem = 1
      proc { drop_down(c) }
    end
    widget("FXListBox") do |p|
      c = FXListBox.new(p, :opts => LISTBOX_NORMAL|FRAME_SUNKEN|FRAME_THICK|LAYOUT_FIX_WIDTH, :width => 160)
      {"Open" => "fileopen", "Save" => "filesave", "Copy" => "copy", "Paste" => "paste"}.each { |t, i| c.appendItem(t, icon(i)) }
      c.numVisible = 4
      c.currentItem = 1
      proc { drop_down(c) }
    end
    widget("FXTreeListBox") do |p|
      c = FXTreeListBox.new(p, :opts => TREELISTBOX_NORMAL|FRAME_SUNKEN|FRAME_THICK|LAYOUT_FIX_WIDTH, :width => 180)
      fruits = c.appendItem(nil, "Fruits")
      %w[Apple Banana Cherry].each { |t| c.appendItem(fruits, t) }
      c.appendItem(nil, "Vegetables")
      fruits.expanded = true
      c.currentItem = fruits.first
      c.numVisible = 5
      proc { drop_down(c) }
    end
    widget("FXOptionMenu") do |p|
      pane = FXPopup.new(p)
      FRUITS.first(4).each { |t| FXOption.new(pane, t, :opts => JUSTIFY_HZ_APART|ICON_AFTER_TEXT) }
      @keep << pane
      FXOptionMenu.new(p, pane, :opts => FRAME_RAISED|FRAME_THICK|JUSTIFY_HZ_APART|ICON_AFTER_TEXT)
      nil
    end
    widget("FXOption") do |p|
      pane = FXPopup.new(p)
      FRUITS.first(4).each { |t| FXOption.new(pane, t, :opts => JUSTIFY_HZ_APART|ICON_AFTER_TEXT) }
      @keep << pane
      menu = FXOptionMenu.new(p, pane, :opts => FRAME_RAISED|FRAME_THICK|JUSTIFY_HZ_APART|ICON_AFTER_TEXT)
      proc { popup(pane, menu, width: menu.width) }
    end
    widget("FXDirList", width: 260, height: 220) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL|FRAME_SUNKEN|FRAME_THICK, :padding => 0)
      d = FXDirList.new(f, :opts => TREELIST_BROWSESELECT|TREELIST_SHOWS_LINES|TREELIST_SHOWS_BOXES|LAYOUT_FILL)
      d.directory = "/usr"
      proc { d.makeItemVisible(d.currentItem); [] }
    end
    widget("FXDirBox") do |p|
      d = FXDirBox.new(p, :opts => FRAME_SUNKEN|FRAME_THICK|LAYOUT_FIX_WIDTH, :width => 200)
      d.directory = "/usr/share"
      d.numVisible = 4
      proc { drop_down(d) }
    end
    widget("FXDriveBox") do |p|
      d = FXDriveBox.new(p, :opts => FRAME_SUNKEN|FRAME_THICK|LAYOUT_FIX_WIDTH, :width => 200)
      proc { d.currentItem = 0 if d.numItems > 0; [] }
    end
    widget("FXFileList", width: 420, height: 200) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL|FRAME_SUNKEN|FRAME_THICK, :padding => 0)
      l = FXFileList.new(f, :opts => ICONLIST_MINI_ICONS|ICONLIST_BROWSESELECT|ICONLIST_AUTOSIZE|LAYOUT_FILL)
      l.directory = File.join(ROOT, "examples")
      nil
    end
    widget("FXDirSelector", width: 360, height: 260) do |p|
      FXDirSelector.new(p, :opts => LAYOUT_FILL).directory = "/usr"
      nil
    end
    widget("FXFileSelector", width: 500, height: 300) do |p|
      s = FXFileSelector.new(p, :opts => LAYOUT_FILL)
      s.directory = File.join(ROOT, "examples")
      s.patternList = ["Ruby files (*.rb)", "All files (*)"]
      nil
    end
    widget("FXFontSelector", width: 480, height: 340) do |p|
      FXFontSelector.new(p, :opts => LAYOUT_FILL)
      nil
    end
  end

  def fill_tree(tree)
    folder, open, doc = icon("minifolder"), icon("minifolderopen"), icon("minidoc")
    root = tree.appendItem(nil, "fxruby", open, folder)
    examples = tree.appendItem(root, "examples", open, folder)
    tree.appendItem(examples, "button.rb", doc, doc)
    tree.appendItem(examples, "hello.rb", doc, doc)
    tree.appendItem(root, "lib", open, folder)
    tree.appendItem(tree.lastItem.last, "fox16.rb", doc, doc)
    tree.appendItem(root, "README.md", doc, doc)
    tree.expandTree(root)
    tree.expandTree(examples)
    tree.selectItem(examples.first)
  end

  def file_menu(owner)
    @keep << (pane = FXMenuPane.new(owner))
    FXMenuCommand.new(pane, "&Open...\tCtrl-O", icon("fileopen"))
    FXMenuCommand.new(pane, "&Save\tCtrl-S", icon("filesave"))
    FXMenuSeparator.new(pane)
    FXMenuCommand.new(pane, "&Quit\tCtrl-Q")
    pane
  end

  def menu_bar(p)
    bar = FXMenuBar.new(p, LAYOUT_SIDE_TOP|LAYOUT_FILL_X)
    file = FXMenuTitle.new(bar, "&File", nil, file_menu(p))
    %w[&Edit &View &Help].each do |text|
      pane = FXMenuPane.new(p)
      FXMenuCommand.new(pane, "Nothing")
      @keep << pane
      FXMenuTitle.new(bar, text, nil, pane)
    end
    file
  end

  def define_menu_widgets
    widget("FXMenuBar", width: 300) do |p|
      menu_bar(p)
      nil
    end
    widget("FXMenuTitle", width: 300) do |p|
      title = menu_bar(p)
      proc { popup(title.menu, title) }
    end
    menu = proc do |name, &fill|
      widget(name, width: 200) do |p|
        pane = FXMenuPane.new(p)
        @keep << pane
        instance_exec(pane, &fill)
        b = FXMenuButton.new(p, "Menu", nil, pane, :opts => MENUBUTTON_DOWN|FRAME_RAISED|FRAME_THICK|JUSTIFY_NORMAL|ICON_AFTER_TEXT)
        proc { popup(pane, b) }
      end
    end
    menu.call("FXMenuPane") do |pane|
      FXMenuCommand.new(pane, "&Open...\tCtrl-O", icon("fileopen"))
      FXMenuCommand.new(pane, "&Save\tCtrl-S", icon("filesave"))
      FXMenuSeparator.new(pane)
      FXMenuCommand.new(pane, "&Quit\tCtrl-Q")
    end
    menu.call("FXMenuButton") do |pane|
      FXMenuCommand.new(pane, "First")
      FXMenuCommand.new(pane, "Second")
      FXMenuCommand.new(pane, "Third")
    end
    menu.call("FXMenuCommand") do |pane|
      FXMenuCommand.new(pane, "Cu&t\tCtrl-X", icon("cut"))
      FXMenuCommand.new(pane, "&Copy\tCtrl-C", icon("copy"))
      FXMenuCommand.new(pane, "&Paste\tCtrl-V", icon("paste")).disable
    end
    menu.call("FXMenuCheck") do |pane|
      FXMenuCheck.new(pane, "Show &toolbar").check = TRUE
      FXMenuCheck.new(pane, "Show &status bar").check = FALSE
    end
    menu.call("FXMenuRadio") do |pane|
      FXMenuRadio.new(pane, "&Icons")
      FXMenuRadio.new(pane, "&List").check = TRUE
      FXMenuRadio.new(pane, "&Details")
    end
    menu.call("FXMenuCaption") do |pane|
      FXMenuCaption.new(pane, "Clipboard")
      FXMenuSeparator.new(pane)
      FXMenuCommand.new(pane, "&Copy\tCtrl-C", icon("copy"))
      FXMenuCommand.new(pane, "&Paste\tCtrl-V", icon("paste"))
    end
    menu.call("FXMenuSeparator") do |pane|
      FXMenuCommand.new(pane, "Above")
      FXMenuSeparator.new(pane)
      FXMenuCommand.new(pane, "Below")
    end
    widget("FXMenuCascade", width: 200) do |p|
      pane, sub = FXMenuPane.new(p), FXMenuPane.new(p)
      @keep << pane << sub
      FXMenuCommand.new(pane, "&New")
      cascade = FXMenuCascade.new(pane, "Open &recent", nil, sub)
      FXMenuCommand.new(pane, "&Quit")
      FXMenuCommand.new(sub, "button.rb")
      FXMenuCommand.new(sub, "hello.rb")
      b = FXMenuButton.new(p, "Menu", nil, pane, :opts => MENUBUTTON_DOWN|FRAME_RAISED|FRAME_THICK|JUSTIFY_NORMAL|ICON_AFTER_TEXT)
      proc do
        popup(pane, b)
        settle(100)
        [pane, popup(sub, cascade, :right)]
      end
    end
    widget("FXScrollPane", width: 200) do |p|
      pane = FXScrollPane.new(p, 5)
      @keep << pane
      1.upto(20) { |i| FXMenuCommand.new(pane, "Entry #{i}") }
      b = FXMenuButton.new(p, "Menu", nil, pane, :opts => MENUBUTTON_DOWN|FRAME_RAISED|FRAME_THICK|JUSTIFY_NORMAL|ICON_AFTER_TEXT)
      proc { popup(pane, b) }
    end
    widget("FXPopup", width: 200) do |p|
      pane = FXPopup.new(p)
      @keep << pane
      FXLabel.new(pane, "Any widget can be\nplaced in a popup")
      FXSlider.new(pane, :opts => SLIDER_HORIZONTAL|LAYOUT_FILL_X).value = 30
      b = FXMenuButton.new(p, "Popup", nil, pane, :opts => MENUBUTTON_DOWN|FRAME_RAISED|FRAME_THICK|JUSTIFY_NORMAL|ICON_AFTER_TEXT)
      proc { popup(pane, b) }
    end
  end

  def define_layout_widgets
    widget("FXPacker", width: 300, height: 170) do |p|
      f = FXPacker.new(p, :opts => LAYOUT_FILL|FRAME_SUNKEN)
      box(f, "LAYOUT_SIDE_TOP", RED, LAYOUT_SIDE_TOP|LAYOUT_FILL_X)
      box(f, "LAYOUT_SIDE_BOTTOM", GREEN, LAYOUT_SIDE_BOTTOM|LAYOUT_FILL_X)
      box(f, "LAYOUT_SIDE_LEFT", BLUE, LAYOUT_SIDE_LEFT|LAYOUT_FILL_Y)
      box(f, "LAYOUT_FILL", YELLOW)
      nil
    end
    widget("FXHorizontalFrame", width: 260) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL|FRAME_SUNKEN)
      box(f, "1", RED)
      box(f, "2", GREEN)
      box(f, "3", BLUE)
      nil
    end
    widget("FXVerticalFrame", width: 160) do |p|
      f = FXVerticalFrame.new(p, LAYOUT_FILL|FRAME_SUNKEN)
      box(f, "1", RED)
      box(f, "2", GREEN)
      box(f, "3", BLUE)
      nil
    end
    widget("FXMatrix") do |p|
      m = FXMatrix.new(p, 2, MATRIX_BY_COLUMNS|LAYOUT_FILL|FRAME_SUNKEN)
      {"Name:" => "Ruby", "Color:" => "red", "Hardness:" => "9"}.each do |l, v|
        FXLabel.new(m, l)
        FXTextField.new(m, 16).text = v
      end
      nil
    end
    widget("FXGroupBox", width: 200) do |p|
      g = FXGroupBox.new(p, "Alignment", :opts => GROUPBOX_TITLE_LEFT|FRAME_RIDGE|LAYOUT_FILL)
      FXRadioButton.new(g, "Left").checkState = TRUE
      FXRadioButton.new(g, "Center")
      FXRadioButton.new(g, "Right")
      nil
    end
    widget("FXSplitter", width: 320, height: 130) do |p|
      s = FXSplitter.new(p, SPLITTER_HORIZONTAL|LAYOUT_FILL|FRAME_SUNKEN)
      box(s, "Left", RED).width = 90
      box(s, "Middle", GREEN).width = 110
      box(s, "Right", BLUE)
      nil
    end
    widget("FX4Splitter", width: 260, height: 180) do |p|
      s = FX4Splitter.new(p, FOURSPLITTER_NORMAL|LAYOUT_FILL|FRAME_SUNKEN)
      box(s, "Top left", RED)
      box(s, "Top right", GREEN)
      box(s, "Bottom left", BLUE)
      box(s, "Bottom right", YELLOW)
      nil
    end
    widget("FXSpring", width: 320) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL_X|FRAME_SUNKEN)
      {1 => RED, 2 => GREEN, 3 => BLUE}.each do |size, color|
        s = FXSpring.new(f, :opts => LAYOUT_FILL_X, :relw => size, :padding => 0)
        box(s, size.to_s, color)
      end
      nil
    end
    widget("FXScrollWindow", width: 240, height: 150) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL|FRAME_SUNKEN|FRAME_THICK, :padding => 0)
      s = FXScrollWindow.new(f, :opts => LAYOUT_FILL)
      m = FXMatrix.new(s, 4, MATRIX_BY_COLUMNS|LAYOUT_FILL)
      1.upto(24) { |i| FXButton.new(m, "Button #{i}") }
      nil
    end
    widget("FXScrollCorner", width: 180, height: 120) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL|FRAME_SUNKEN|FRAME_THICK, :padding => 0)
      s = FXScrollWindow.new(f, :opts => LAYOUT_FILL|HSCROLLER_ALWAYS|VSCROLLER_ALWAYS)
      FXLabel.new(s, "The scroll corner is\nlocated between both\nscroll bars of a\nscroll area.\n\n\n\n", :opts => JUSTIFY_LEFT|LAYOUT_FIX_WIDTH|LAYOUT_FIX_HEIGHT, :width => 300, :height => 200)
      nil
    end
    widget("FXTabBar") do |p|
      t = FXTabBar.new(p)
      %w[General Colors Fonts].each { |text| FXTabItem.new(t, text) }
      t.current = 1
      nil
    end
    widget("FXTabItem") do |p|
      t = FXTabBar.new(p)
      {" Open" => "fileopen", " Save" => "filesave", " Zoom" => "zoom"}.each { |text, i| FXTabItem.new(t, text, icon(i)) }
      nil
    end
    widget("FXTabBook", width: 280, height: 150) do |p|
      t = FXTabBook.new(p, :opts => LAYOUT_FILL)
      %w[General Colors Fonts].each do |text|
        FXTabItem.new(t, text)
        page = FXVerticalFrame.new(t, FRAME_RAISED|FRAME_THICK|LAYOUT_FILL)
        FXLabel.new(page, "This is the page \"#{text}\".")
        FXCheckButton.new(page, "Enable").checkState = TRUE
      end
      nil
    end
    widget("FXSwitcher", width: 280) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL_X)
      s = FXSwitcher.new(p, :opts => LAYOUT_FILL|FRAME_SUNKEN)
      {"Page 1" => RED, "Page 2" => GREEN, "Page 3" => BLUE}.each_with_index do |(text, color), i|
        FXButton.new(f, text, nil, s, FXSwitcher::ID_OPEN_FIRST + i)
        box(s, "Content of page #{i + 1}", color)
      end
      s.current = 1
      nil
    end
    widget("FXShutter", width: 150, height: 250) { |p| shutter(p); nil }
    widget("FXShutterItem", width: 150, height: 250) { |p| shutter(p).current = 1; nil }
    widget("FXStatusBar", width: 320) do |p|
      status_bar(p)
      nil
    end
    widget("FXStatusLine", width: 320) do |p|
      l = FXStatusLine.new(p)
      l.layoutHints = LAYOUT_FILL_X
      l.normalText = "Ready."
      l.text = "Ready."
      nil
    end
    widget("FXDragCorner", width: 120, height: 60) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL|FRAME_SUNKEN, :padding => 0)
      FXDragCorner.new(f).layoutHints = LAYOUT_RIGHT|LAYOUT_BOTTOM
      nil
    end
  end

  def status_bar(p)
    s = FXStatusBar.new(p, :opts => LAYOUT_SIDE_BOTTOM|LAYOUT_FILL_X|STATUSBAR_WITH_DRAGCORNER)
    s.statusLine.normalText = "Ready."
    s.statusLine.text = "Ready."
    FXLabel.new(s, "12:34", :opts => LAYOUT_RIGHT|LAYOUT_CENTER_Y|FRAME_SUNKEN)
    s
  end

  def shutter(p)
    s = FXShutter.new(p, :opts => FRAME_SUNKEN|LAYOUT_FILL, :padding => 0, :hSpacing => 0, :vSpacing => 0)
    {"Files" => {"Open" => "fileopen", "Save" => "filesave"}, "Clipboard" => {"Copy" => "copy", "Paste" => "paste"}, "View" => {"Zoom" => "zoom"}}.each do |title, buttons|
      item = FXShutterItem.new(s, title, nil, LAYOUT_FILL|LAYOUT_TOP|LAYOUT_LEFT)
      buttons.each do |text, i|
        b = FXButton.new(item.content, text, icon(i), :opts => BUTTON_TOOLBAR|TEXT_BELOW_ICON|LAYOUT_FILL_X)
        b.backColor = item.content.backColor
        b.textColor = FXRGB(255, 255, 255)
      end
    end
    s
  end

  def tool_buttons(p)
    %w[fileopen filesave].each { |i| FXButton.new(p, "", icon(i), :opts => BUTTON_TOOLBAR|FRAME_RAISED) }
    FXVerticalSeparator.new(p, :opts => SEPARATOR_GROOVE|LAYOUT_FILL_Y)
    %w[cut copy paste].each { |i| FXButton.new(p, "", icon(i), :opts => BUTTON_TOOLBAR|FRAME_RAISED) }
  end

  def define_docking_widgets
    widget("FXToolBar", width: 260) do |p|
      tool_buttons(FXToolBar.new(p, FRAME_RAISED|LAYOUT_SIDE_TOP|LAYOUT_FILL_X))
      nil
    end
    widget("FXToolBarGrip", width: 260) do |p|
      bar = FXToolBar.new(p, FRAME_RAISED|LAYOUT_SIDE_TOP|LAYOUT_FILL_X)
      FXToolBarGrip.new(bar, :opts => TOOLBARGRIP_DOUBLE)
      tool_buttons(bar)
      nil
    end
    widget("FXToolBarTab", width: 260) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL_X|FRAME_RAISED)
      FXToolBarTab.new(f)
      tool_buttons(f)
      nil
    end
    widget("FXDockSite", width: 340, height: 170) do |p|
      site = FXDockSite.new(p, :opts => LAYOUT_SIDE_TOP|LAYOUT_FILL_X)
      shell = FXToolBarShell.new(p)
      @keep << shell
      2.times do
        bar = FXToolBar.new(site, shell, LAYOUT_DOCK_SAME|LAYOUT_SIDE_TOP|FRAME_RAISED)
        FXToolBarGrip.new(bar, bar, FXToolBar::ID_TOOLBARGRIP, TOOLBARGRIP_DOUBLE)
        %w[cut copy paste].each { |i| FXButton.new(bar, "", icon(i), :opts => BUTTON_TOOLBAR|FRAME_RAISED) }
      end
      box(p, "Content", YELLOW)
      nil
    end
    dock_bar = proc do |p|
      site = FXDockSite.new(p, :opts => LAYOUT_SIDE_LEFT|LAYOUT_FILL_Y)
      shell = FXToolBarShell.new(p)
      @keep << shell
      bar = FXDockBar.new(site, shell, LAYOUT_SIDE_LEFT|LAYOUT_FILL_Y|FRAME_RAISED)
      FXDockTitle.new(bar, "Tools", bar, FXToolBar::ID_TOOLBARGRIP, LAYOUT_SIDE_TOP|LAYOUT_FILL_X)
      l = FXList.new(bar, :opts => LAYOUT_FILL_Y|LAYOUT_FIX_WIDTH|FRAME_SUNKEN, :width => 110)
      %w[Pencil Brush Eraser].each { |t| l.appendItem(t) }
      box(p, "Content", YELLOW)
      nil
    end
    widget("FXDockBar", width: 300, height: 150, &dock_bar)
    widget("FXDockTitle", width: 300, height: 150, &dock_bar)
    toplevel("FXToolBarShell") do |owner|
      shell = FXToolBarShell.new(owner)
      bar = FXToolBar.new(shell, FRAME_RAISED|LAYOUT_FILL_X)
      FXToolBarGrip.new(bar, :opts => TOOLBARGRIP_DOUBLE)
      tool_buttons(bar)
      shell
    end
  end

  def mdi_child(client, title, x, y, w, h, text)
    child = FXMDIChild.new(client, title, icon("minidoc"), nil, 0, x, y, w, h)
    FXText.new(child, :opts => LAYOUT_FILL).text = text
    child
  end

  def define_mdi_widgets
    widget("FXMDIClient", width: 400, height: 240) do |p|
      client = FXMDIClient.new(p, LAYOUT_FILL)
      mdi_child(client, "First document", 15, 15, 220, 130, "First")
      second = mdi_child(client, "Second document", 120, 75, 230, 130, "Second")
      proc { client.setActiveChild(second); second.setFocus; [] }
    end
    widget("FXMDIChild", width: 300, height: 180) do |p|
      client = FXMDIClient.new(p, LAYOUT_FILL)
      child = mdi_child(client, "Document", 15, 15, 240, 120, "Content of the child window")
      proc { client.setActiveChild(child); child.setFocus; [] }
    end
    {
      "FXMDIDeleteButton" => "Close", "FXMDIMaximizeButton" => "Maximize",
      "FXMDIMinimizeButton" => "Minimize", "FXMDIRestoreButton" => "Restore"
    }.each do |name, text|
      widget(name) do |p|
        f = FXHorizontalFrame.new(p)
        Fox.const_get(name).new(f, :opts => FRAME_RAISED|LAYOUT_CENTER_Y)
        FXLabel.new(f, text)
        nil
      end
    end
    widget("FXMDIMenu", width: 320, height: 240) do |p|
      client = FXMDIClient.new(p, LAYOUT_FILL)
      child = mdi_child(client, "Document", 15, 15, 240, 160, "")
      client.setActiveChild(child)
      menu = FXMDIMenu.new(p, client)
      @keep << menu
      proc do
        menu.create
        client.setActiveChild(child)
        child.setFocus
        x, y = child.translateCoordinatesTo(@app.rootWindow, 6, 24)
        menu.popup(nil, x, y, menu.defaultWidth, menu.defaultHeight)
        menu
      end
    end
    widget("FXMDIWindowButton", width: 200) do |p|
      bar = FXMenuBar.new(p, LAYOUT_SIDE_TOP|LAYOUT_FILL_X)
      menu = FXMDIMenu.new(p)
      @keep << menu
      b = FXMDIWindowButton.new(bar, menu, :opts => LAYOUT_LEFT|LAYOUT_CENTER_Y)
      b.icon = icon("minidoc")
      FXMenuTitle.new(bar, "&File", nil, file_menu(p))
      nil
    end
  end

  def define_picture_widgets
    widget("FXImageFrame") do |p|
      FXImageFrame.new(p, picture, :opts => FRAME_SUNKEN|FRAME_THICK)
      nil
    end
    widget("FXImageView", width: 200, height: 150) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL|FRAME_SUNKEN|FRAME_THICK, :padding => 0)
      FXImageView.new(f, picture(FXPNGImage, 5), :opts => LAYOUT_FILL)
      nil
    end
    widget("FXBitmapFrame") do |p|
      # A circle
      data = 64.times.map { |y| 64.times.each_slice(8).map { |xs| xs.sum { |x| (x - 31.5)**2 + (y - 31.5)**2 < 800 ? 1 << (x % 8) : 0 } } }.flatten
      bitmap = FXBitmap.new(@app, data.pack("C*"), BITMAP_KEEP, 64, 64)
      bitmap.create
      @keep << bitmap
      f = FXBitmapFrame.new(p, bitmap, :opts => FRAME_SUNKEN|FRAME_THICK, :padding => 4)
      f.onColor = FXRGB(30, 60, 160)
      f.offColor = FXRGB(255, 255, 255)
      nil
    end
    widget("FXCanvas") do |p|
      c = FXCanvas.new(p, :opts => FRAME_SUNKEN|LAYOUT_FIX_WIDTH|LAYOUT_FIX_HEIGHT, :width => 260, :height => 140)
      c.connect(SEL_PAINT) do |_, _, event|
        FXDCWindow.new(c, event) do |dc|
          dc.foreground = FXRGB(255, 255, 255)
          dc.fillRectangle(0, 0, c.width, c.height)
          dc.foreground = FXRGB(220, 60, 50)
          dc.fillEllipse(20, 30, 80, 80)
          dc.foreground = FXRGB(60, 150, 70)
          dc.fillPolygon([FXPoint.new(90, 110), FXPoint.new(135, 30), FXPoint.new(180, 110)])
          dc.foreground = FXRGB(50, 90, 200)
          dc.lineWidth = 3
          dc.drawRectangle(165, 45, 75, 50)
          dc.foreground = FXRGB(0, 0, 0)
          dc.font = @app.normalFont
          dc.drawText(180, 75, "Drawing")
        end
      end
      nil
    end
    widget("FXRulerView", width: 320, height: 220) do |p|
      f = FXHorizontalFrame.new(p, LAYOUT_FILL|FRAME_SUNKEN|FRAME_THICK, :padding => 0)
      r = FXRulerView.new(f, :opts => LAYOUT_FILL)
      r.documentWidth = 250
      r.documentHeight = 180
      box(r, "The content is\nsurrounded by rulers", YELLOW)
      nil
    end
    widget("FXGLCanvas") do |p|
      visual = FXGLVisual.new(@app, VISUAL_DOUBLEBUFFER)
      @keep << visual
      c = FXGLCanvas.new(p, visual, nil, 0, LAYOUT_FIX_WIDTH|LAYOUT_FIX_HEIGHT, 0, 0, 200, 160)
      c.connect(SEL_PAINT) do
        c.makeCurrent
        GL.Viewport(0, 0, c.width, c.height)
        GL.ClearColor(0.1, 0.1, 0.2, 1.0)
        GL.Clear(GL::COLOR_BUFFER_BIT)
        GL.Begin(GL::TRIANGLES)
        [[1, 0, 0, -0.7, -0.7], [0, 1, 0, 0.7, -0.7], [0, 0, 1, 0, 0.75]].each do |r, g, b, x, y|
          GL.Color3f(r, g, b)
          GL.Vertex2f(x, y)
        end
        GL.End
        c.swapBuffers
        c.makeNonCurrent
      end
      nil
    end
    widget("FXGLViewer") do |p|
      visual = FXGLVisual.new(@app, VISUAL_DOUBLEBUFFER)
      @keep << visual
      v = FXGLViewer.new(p, visual, nil, 0, LAYOUT_FIX_WIDTH|LAYOUT_FIX_HEIGHT, 0, 0, 260, 200)
      scene = FXGLGroup.new
      blue = FXMaterial.new
      blue.ambient = FXVec4f.new(0.1, 0.1, 0.3, 1.0)
      blue.diffuse = FXVec4f.new(0.3, 0.4, 0.9, 1.0)
      blue.specular = FXVec4f.new(0.5, 0.5, 0.5, 1.0)
      blue.emission = FXVec4f.new(0.0, 0.0, 0.0, 1.0)
      blue.shininess = 30.0
      scene.append(FXGLCube.new(-1.2, 0.0, 0.0, 1.0, 1.0, 1.0, blue))
      scene.append(FXGLSphere.new(0.2, 0.0, 0.0, 0.6, blue))
      scene.append(FXGLCone.new(1.4, -0.5, 0.0, 1.1, 0.5, blue))
      @keep << scene
      v.scene = scene
      proc do
        v.orientation = FXQuatf.new(0.4, -0.5, 0.0)
        v.setBounds(FXRangef.new(-1.8, 2.0, -0.8, 0.8, -0.8, 0.8))
        v.update
        []
      end
    end
  end

  def define_dialogs
    toplevel("FXMainWindow", width: 380, height: 220) do
      w = FXMainWindow.new(@app, "FXMainWindow", nil, nil, DECOR_ALL)
      menu_bar(w)
      tool_buttons(FXToolBar.new(w, FRAME_RAISED|LAYOUT_SIDE_TOP|LAYOUT_FILL_X))
      status_bar(w)
      f = FXHorizontalFrame.new(w, LAYOUT_FILL|FRAME_SUNKEN|FRAME_THICK, :padding => 0)
      FXText.new(f, :opts => LAYOUT_FILL).text = "Main window with menu bar, tool bar and status bar"
      w
    end
    toplevel("FXDialogBox") do |owner|
      d = FXDialogBox.new(owner, "Login")
      v = FXVerticalFrame.new(d, LAYOUT_FILL)
      m = FXMatrix.new(v, 2, MATRIX_BY_COLUMNS|LAYOUT_FILL)
      FXLabel.new(m, "User:")
      FXTextField.new(m, 20).text = "guest"
      FXLabel.new(m, "Password:")
      FXTextField.new(m, 20, :opts => TEXTFIELD_NORMAL|TEXTFIELD_PASSWD).text = "secret"
      f = FXHorizontalFrame.new(v, LAYOUT_FILL_X|PACK_UNIFORM_WIDTH)
      FXButton.new(f, "&OK", nil, d, FXDialogBox::ID_ACCEPT, BUTTON_NORMAL|LAYOUT_RIGHT, :padLeft => 20, :padRight => 20)
      FXButton.new(f, "&Cancel", nil, d, FXDialogBox::ID_CANCEL, BUTTON_NORMAL|LAYOUT_RIGHT, :padLeft => 20, :padRight => 20)
      d
    end
    toplevel("FXMessageBox") do |owner|
      FXMessageBox.new(owner, "Question", "Do you want to save the changes?", icon("penguin"), MBOX_YES_NO_CANCEL)
    end
    toplevel("FXInputDialog") do |owner|
      d = FXInputDialog.new(owner, "Input", "What is your name?", icon("penguin"))
      d.text = "Ruby"
      d
    end
    toplevel("FXChoiceBox", height: 220) do |owner|
      FXChoiceBox.new(owner, "Choice", "Select your favorite fruit:", icon("penguin"), FRUITS)
    end
    toplevel("FXProgressDialog") do |owner|
      d = FXProgressDialog.new(owner, "Progress", "Copying files...", PROGRESSDIALOG_NORMAL|PROGRESSDIALOG_CANCEL)
      d.total = 100
      d.progress = 40
      d
    end
    toplevel("FXSearchDialog") do |owner|
      d = FXSearchDialog.new(owner, "Search")
      d.searchText = "ruby"
      d
    end
    toplevel("FXReplaceDialog") do |owner|
      d = FXReplaceDialog.new(owner, "Replace")
      d.searchText = "ruby"
      d.replaceText = "Ruby"
      d
    end
    toplevel("FXColorDialog") do |owner|
      d = FXColorDialog.new(owner, "Select a color")
      d.rgba = FXRGB(70, 130, 200)
      d
    end
    toplevel("FXFontDialog", width: 500, height: 360) { |owner| FXFontDialog.new(owner, "Select a font") }
    toplevel("FXDirDialog", width: 360, height: 280) do |owner|
      d = FXDirDialog.new(owner, "Select a directory")
      d.directory = "/usr"
      [d, proc { d.directory = "/usr"; [] }]
    end
    toplevel("FXFileDialog", width: 520, height: 300) do |owner|
      d = FXFileDialog.new(owner, "Open a file")
      d.directory = File.join(ROOT, "examples")
      d.patternList = ["Ruby files (*.rb)", "All files (*)"]
      d
    end
    toplevel("FXPrintDialog") { |owner| FXPrintDialog.new(owner, "Print") }
    toplevel("FXWizard", width: 480, height: 300) do |owner|
      w = FXWizard.new(owner, "Setup", picture)
      page = FXVerticalFrame.new(w.container, LAYOUT_FILL)
      FXLabel.new(page, "Welcome to the setup.\n\nPress \"Next\" to continue.", :opts => JUSTIFY_LEFT)
      FXCheckButton.new(page, "Install examples").checkState = TRUE
      FXLabel.new(FXVerticalFrame.new(w.container, LAYOUT_FILL), "Second page")
      w
    end
    toplevel("FXSplashWindow") do |owner|
      FXSplashWindow.new(owner, picture(FXPNGIcon, 5), SPLASH_SIMPLE, 5000)
    end
    toplevel("FXSplashScreen") do |owner|
      FXSplashScreen.new(owner, "Starting", "Welcome!\nThe application is starting.\n", proc {})
    end
  end
end

if __FILE__ == $0
  Fox::FXApp.new("WidgetImages", "FXRuby") do |app|
    # Directory widgets show the current directory at first
    Dir.chdir("/usr")
    images = WidgetImages.new(app)
    app.create
    images.run(ARGV)
  end
end
