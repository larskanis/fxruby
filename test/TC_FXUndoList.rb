require 'test/unit'
require 'fox16'
require 'fox16/undolist'

class DummyCommand < Fox::FXCommand
  def undo ; end
  def redo ; end
  def undoName
    "My Undo Name"
  end
  def redoName
    "My Redo Name"
  end
end

class TC_FXUndoList < Test::Unit::TestCase
  include Fox

  def test_cut_with_nil_marker
    undoList = FXUndoList.new
    assert_nothing_raised {
      undoList.cut
    }
  end

  def test_undoName
    undoList = FXUndoList.new
    assert_nil(undoList.undoName)
    c = DummyCommand.new
    undoList.add(c)
    assert_equal(c.undoName, undoList.undoName)
  end

  def test_redoName
    undoList = FXUndoList.new
    assert_nil(undoList.redoName)
    c = DummyCommand.new
    undoList.add(c)
    undoList.undo
    assert_equal(c.redoName, undoList.redoName)
  end

  # Command that logs its calls and is optionally mergeable
  class LogCommand < FXCommand
    attr_reader :name, :size
    def initialize(log, name, size: 1, merge: false, &block)
      @log, @name, @size, @merge, @block = log, name, size, merge, block
    end
    def undo
      @log << "undo #{@name}"
      @block&.call
    end
    def redo
      @log << "redo #{@name}"
      @block&.call
    end
    def canMerge?
      @merge
    end
    def mergeWith(command)
      return false unless command.canMerge?
      @name += command.name
      @size += command.size
      true
    end
  end

  # Records messages like a widget would receive them
  class Receiver < FXObject
    attr_reader :received
    def handle(sender, sel, ptr)
      @received = [Fox.FXSELTYPE(sel), Fox.FXSELID(sel), ptr]
      1
    end
  end

  def setup
    @log = []
    @list = FXUndoList.new
  end

  def cmd(name, **opts, &block)
    LogCommand.new(@log, name, **opts, &block)
  end

  def test_command_defaults
    c = FXCommand.new
    assert_equal("Undo", c.undoName)
    assert_equal("Redo", c.redoName)
    assert_equal(false, c.canMerge?)
    assert_equal(false, c.mergeWith(c))
    assert_raise(NotImplementedError) { c.undo }
    assert_raise(NotImplementedError) { c.redo }
  end

  def test_counts_and_size
    @list.add(cmd("a", size: 3))
    @list.add(cmd("b", size: 4))
    assert_equal([2, 0, 7, 7], [@list.undoCount, @list.redoCount, @list.size, @list.undoSize])
    @list.undo
    assert_equal([1, 1, 3], [@list.undoCount, @list.redoCount, @list.size])
    @list.redo
    assert_equal([2, 0, 7], [@list.undoCount, @list.redoCount, @list.size])
  end

  def test_merge
    @list.add(cmd("a", size: 2, merge: true))
    @list.add(cmd("b", size: 3, merge: true), true)
    assert_equal(["redo b"], @log)
    assert_equal([1, 5, "ab"], [@list.undoCount, @list.size, @list.current.name])
    @list.add(cmd("c", merge: true), false, false)
    assert_equal(2, @list.undoCount)
    @list.add(cmd("d"))
    assert_equal(3, @list.undoCount)
  end

  def test_no_merge_at_mark
    @list.add(cmd("a", merge: true))
    @list.mark
    @list.add(cmd("b", merge: true))
    assert_equal(2, @list.undoCount)
    assert_equal(false, @list.marked?)
    @list.undo
    assert_equal(true, @list.marked?)
  end

  def test_group
    @list.mark
    @list.begin(FXCommandGroup.new)
    assert_equal(false, @list.marked?)
    @list.add(cmd("a", size: 2))
    @list.begin(FXCommandGroup.new)
    @list.add(cmd("b", size: 3))
    @list.add(cmd("c", size: 4))
    @list.end
    assert_equal([0, 0], [@list.undoCount, @list.size])
    @list.end
    assert_equal([1, 9, "Undo"], [@list.undoCount, @list.size, @list.undoName])

    @list.undo
    assert_equal(["undo c", "undo b", "undo a"], @log)
    assert_equal([0, 1, 0, true], [@list.undoCount, @list.redoCount, @list.size, @list.marked?])
    @log.clear
    @list.redo
    assert_equal(["redo a", "redo b", "redo c"], @log)
    assert_equal([1, 0, 9], [@list.undoCount, @list.redoCount, @list.size])
  end

  def test_merge_in_group
    @list.begin(FXCommandGroup.new)
    @list.add(cmd("a", size: 2, merge: true))
    @list.add(cmd("b", size: 3, merge: true))
    @list.end
    assert_equal([1, 5], [@list.undoCount, @list.size])
    @list.undo
    assert_equal(["undo ab"], @log)
  end

  def test_empty_group_is_dropped
    @list.begin(FXCommandGroup.new)
    @list.end
    assert_equal(false, @list.canUndo?)
  end

  def test_abort
    @list.begin(FXCommandGroup.new)
    @list.add(cmd("a"))
    @list.begin(FXCommandGroup.new)
    @list.add(cmd("b"))
    @list.abort
    @list.end
    @list.undo
    assert_equal(["undo a"], @log)
  end

  def test_group_errors
    assert_raise(RuntimeError) { @list.end }
    assert_raise(RuntimeError) { @list.abort }
    assert_raise(ArgumentError) { @list.begin(nil) }
    assert_raise(ArgumentError) { @list.begin(cmd("a")) }
    @list.begin(FXCommandGroup.new)
    assert_raise(RuntimeError) { @list.undo }
    assert_raise(RuntimeError) { @list.redo }
    @list.clear
    assert_raise(RuntimeError) { @list.end }
  end

  def test_busy
    busy = []
    @list.add(cmd("a") { busy << @list.busy? }, true)
    @list.undo
    @list.redo
    assert_equal([true, true, true], busy)
    assert_equal(false, @list.busy?)
  end

  def test_add_while_busy
    @list.add(cmd("a") { @list.add(cmd("b")) })
    assert_raise(RuntimeError) { @list.undo }
    assert_equal(false, @list.busy?)
  end

  def test_trimCount
    %w[a b c d].each { |n| @list.add(cmd(n, size: 2)) }
    @list.trimCount(2)
    assert_equal([2, 4], [@list.undoCount, @list.size])
    @list.undoAll
    assert_equal(["undo d", "undo c"], @log)
  end

  def test_trimSize
    %w[a b c d].each { |n| @list.add(cmd(n, size: 2)) }
    @list.trimSize(5)
    assert_equal([2, 4], [@list.undoCount, @list.size])
    @list.undoAll
    assert_equal(["undo d", "undo c"], @log)
    assert_equal(0, @list.size)
  end

  def test_count_messages
    3.times { |i| @list.add(cmd(i.to_s)) }
    @list.undo
    { FXUndoList::ID_UNDO_COUNT => 2, FXUndoList::ID_REDO_COUNT => 1 }.each do |id, count|
      receiver = Receiver.new
      assert_equal(1, @list.handle(receiver, Fox.MKUINT(id, SEL_UPDATE), nil))
      assert_equal([SEL_COMMAND, FXWindow::ID_SETINTVALUE, count], receiver.received)
    end
  end

  def test_count_messages_to_widget
    app = FXApp.instance || FXApp.new("TC_FXUndoList", "FXRuby").tap { |a| a.init([]) }
    field = FXTextField.new(FXMainWindow.new(app, "undo"), 5)
    3.times { |i| @list.add(cmd(i.to_s)) }
    @list.undo
    @list.handle(field, Fox.MKUINT(FXUndoList::ID_UNDO_COUNT, SEL_UPDATE), nil)
    assert_equal("2", field.text)
    @list.handle(field, Fox.MKUINT(FXUndoList::ID_REDO_COUNT, SEL_UPDATE), nil)
    assert_equal("1", field.text)
  end
end
