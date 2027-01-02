#
# This is a "pure Ruby" implementation of the FXUndoList and
# FXCommand classes from the standard FOX distribution. Since those
# classes are independent of the rest of FOX this is a simpler (and probably
# more efficient) approach than trying to wrap the original C++ classes.
#
# Notes (by Jeroen, lifted from FXUndoList.cpp):
#
# * When a command is undone, it's moved to the redo list.
# * When a command is redone, it's moved back to the undo list.
# * Whenever adding a new command, the redo list is deleted.
# * At any time, you can trim down the undo list down to a given
#   maximum size or a given number of undo records. This should
#   keep the memory overhead within sensible bounds.
# * To keep track of when we get back to an "unmodified" state, a mark
#   can be set. The <em>mark</em> is basically a counter which is incremented
#   with every undo record added, and decremented when undoing a command.
#   When we get back to 0, we are back to the unmodified state.
#
#   If, after setting the mark, we have called FXUndoList#undo, then
#   the mark can be reached by calling FXUndoList#redo.
#
#   If the marked position is in the redo-list, then adding a new undo
#   record will cause the redo-list to be deleted, and the marked position
#   will become unreachable.
#
#   The marked state may also become unreachable when the undo list is trimmed.
#
# * You can call also kill the redo list without adding a new command
#   to the undo list, although this may cause the marked position to
#   become unreachable.
# * We measure the size of the undo-records in the undo-list; when the
#   records are moved to the redo-list, they usually contain different
#   information!
# * Because we may need to know during execution of a command whether this
#   was due to undoing or directly issued by the user, we keep a flag which
#   is true during an undo or redo operation. See FXUndoList#busy?.
# * Command groups are collections of smaller undo/redo records which are
#   executed as a unit, so that large operations may be broken up into
#   smaller units. See FXUndoList#begin and FXCommandGroup.
# * Command groups may be arbitrarily nested.

require 'fox16/responder'

module Fox

  #
  # The undo list manages a list of undoable (and redoable) commands for a FOX
  # application; it works hand-in-hand with subclasses of {FXCommand} and is
  # an application of the well-known <em>Command</em> pattern. Your application
  # code should implement any number of command classes and then add then to an
  # FXUndoList instance. For an example of how this works, see the textedit
  # example program from the FXRuby distribution.
  #
  # == Class Constants
  #
  # [FXUndoList::ID_UNDO]	Message identifier for the undo method.
  #				When a +SEL_COMMAND+ message with this identifier
  #				is sent to an undo list, it undoes the last command.
  #				FXUndoList also provides a +SEL_UPDATE+ handler for this
  #				identifier, that enables or disables the sender
  #				depending on whether it's possible to undo.
  #
  # [FXUndoList::ID\_UNDO\_ALL]	Message identifier for the "undo all" method. FXUndoList handles both
  #				the +SEL_COMMAND+ and +SEL_UPDATE+ messages for this message
  #				identifier.
  #
  # [FXUndoList::ID_REDO]	Message identifier for the redo method. When a +SEL_COMMAND+ message
  #				with this identifier is sent to an undo list, it redoes the last command.
  #				FXUndoList also provides a +SEL_UPDATE+ handler for this identifier,
  #				that enables or disables the sender depending on whether it's possible to
  #				redo.
  #
  # [FXUndoList::ID\_REDO\_ALL]	Message identifier for the "redo all" method. FXUndoList handles both
  #				the +SEL_COMMAND+ and +SEL_UPDATE+ messages for this message
  #				identifier.
  #
  # [FXUndoList::ID_CLEAR]	Message identifier for the "clear" method. FXUndoList handles both
  #				the +SEL_COMMAND+ and +SEL_UPDATE+ messages for this message
  #				identifier.
  #
  # [FXUndoList::ID_REVERT]	Message identifier for the "revert" method. FXUndoList handles both
  #				the +SEL_COMMAND+ and +SEL_UPDATE+ messages for this message
  #				identifier.
  #
  # [FXUndoList::ID\_UNDO\_COUNT]	Message identifier for the number of undo records. FXUndoList handles
  #				the +SEL_UPDATE+ message for this identifier, by setting the value
  #				of the sender to {#undoCount}.
  #
  # [FXUndoList::ID\_REDO\_COUNT]	Message identifier for the number of redo records. FXUndoList handles
  #				the +SEL_UPDATE+ message for this identifier, by setting the value
  #				of the sender to {#redoCount}.
  #
  class FXUndoList < FXObject

    include Responder

    ID_CLEAR,
    ID_REVERT,
    ID_UNDO,
    ID_REDO,
    ID_UNDO_ALL,
    ID_REDO_ALL,
    ID_UNDO_COUNT,
    ID_REDO_COUNT,
    ID_LAST = enum(0, 9)

    #
    # Returns an initialized FXUndoList instance.
    #
    def initialize
      # Be sure to call base class initialize
      super

      # Set up the message map for this instance
      FXMAPFUNC(SEL_COMMAND, ID_CLEAR,    "onCmdClear")
      FXMAPFUNC(SEL_UPDATE,  ID_CLEAR,    "onUpdClear")
      FXMAPFUNC(SEL_COMMAND, ID_REVERT,   "onCmdRevert")
      FXMAPFUNC(SEL_UPDATE,  ID_REVERT,   "onUpdRevert")
      FXMAPFUNC(SEL_COMMAND, ID_UNDO,     "onCmdUndo")
      FXMAPFUNC(SEL_UPDATE,  ID_UNDO,     "onUpdUndo")
      FXMAPFUNC(SEL_COMMAND, ID_REDO,     "onCmdRedo")
      FXMAPFUNC(SEL_UPDATE,  ID_REDO,     "onUpdRedo")
      FXMAPFUNC(SEL_COMMAND, ID_UNDO_ALL, "onCmdUndoAll")
      FXMAPFUNC(SEL_UPDATE,  ID_UNDO_ALL, "onUpdUndo")
      FXMAPFUNC(SEL_COMMAND, ID_REDO_ALL, "onCmdRedoAll")
      FXMAPFUNC(SEL_UPDATE,  ID_REDO_ALL, "onUpdRedo")
      FXMAPFUNC(SEL_UPDATE,  ID_UNDO_COUNT, "onUpdUndoCount")
      FXMAPFUNC(SEL_UPDATE,  ID_REDO_COUNT, "onUpdRedoCount")

      # Instance variables
      @undolist = []
      @redolist = []
      @groups = []	# currently open command groups, innermost last
      @marker = nil
      @size = 0
      @working = false
    end

    #
    # Cut the redo list
    #
    def cut
      @redolist.clear
      unless @marker.nil?
        @marker = nil if @marker < 0
      end
    end

    #
    # Add new _command_ (an {FXCommand} instance) to the list.
    # If _doit_ is +true+, the command is also executed.
    #
    # The new command is merged with the previous command if _merge_ is +true+,
    # we're not at a marked position and the commands are mergeable (see
    # {FXCommand#canMerge?} and {FXCommand#mergeWith}). Otherwise the new command
    # is appended after the last undo command in the currently active undo
    # group (see {#begin}).
    #
    # All redo commands are deleted, since it is no longer possible to redo
    # from this point.
    #
    # Raises a RuntimeError when called while an undo or redo operation is in
    # progress. Use {#busy?} to check for this.
    #
    def add(command, doit=false, merge=true)
      check_not_working(:add)

      working do
        # Cut redo list
        cut

        # No command given?
        return true if command.nil?

        # Execute it right now?
        command.redo if doit

        # Add to the innermost open group, if any
        list = @groups.empty? ? @undolist : @groups.last.undolist
        previous = list.last
        old_size = previous ? previous.size : 0

        if merge && previous && !marked? && command.canMerge? && previous.mergeWith(command)
          # Merged into previous command, so account for the change in size only
          @size += previous.size - old_size if @groups.empty?
        else
          append(command)
        end
      end

      # Done
      return true
    end

    #
    # Begin undo command sub-group. This begins a new group of commands that
    # are treated as a single command. Must eventually be followed by a
    # matching {#end} (or {#abort}) after recording the sub-commands. The new
    # sub-group _command_ (an {FXCommandGroup} instance) will be appended to its
    # parent group's undo list when {#end} is called.
    #
    #   undoList.begin(FXCommandGroup.new)
    #   undoList.add(command1)
    #   undoList.add(command2)
    #   undoList.end
    #   undoList.undo   # undoes command2 and command1
    #
    def begin(command)
      unless command.is_a?(FXCommandGroup)
        raise ArgumentError, "expected a FXCommandGroup, but got #{command.inspect}"
      end
      check_not_working(:begin)

      # Cut redo list
      cut

      @groups.push(command)
      nil
    end

    #
    # End undo command sub-group. If the sub-group is still empty, it will be
    # dropped; otherwise, the sub-group will be added as a new command into the
    # parent group.
    # A matching {#begin} must have been called previously.
    #
    def end
      check_group(:end)
      check_not_working(:end)

      command = @groups.pop
      append(command) unless command.empty?
      nil
    end

    #
    # Abort the current command sub-group being compiled. All commands
    # already added to the sub-group's undo list will be discarded, without
    # being undone. Enclosing command groups will be left intact.
    # A matching {#begin} must have been called previously.
    #
    def abort
      check_group(:abort)
      check_not_working(:abort)

      @groups.pop
      nil
    end

    #
    # Undo last command. This will move the command to the redo list.
    #
    # Raises a RuntimeError when called between {#begin} and {#end}.
    #
    def undo
      check_no_group(:undo)
      unless @undolist.empty?
        working do
          command = @undolist.pop
          @size -= command.size	# measured before undo
          command.undo
          @redolist.push(command)
          @marker = @marker - 1 unless @marker.nil?
        end
        return true
      end
      return false
    end

    #
    # Redo next command. This will move the command back to the undo list.
    #
    # Raises a RuntimeError when called between {#begin} and {#end}.
    #
    def redo
      check_no_group(:redo)
      unless @redolist.empty?
        working do
          command = @redolist.pop
          command.redo
          @undolist.push(command)
          @size += command.size	# measured after redo
          @marker = @marker + 1 unless @marker.nil?
        end
        return true
      end
      return false
    end

    #
    # Undo all commands
    #
    def undoAll
      undo while canUndo?
    end

    #
    # Redo all commands
    #
    def redoAll
      redo while canRedo?
    end

    #
    # Revert to marked
    #
    def revert
      unless @marker.nil?
        undo while (@marker > 0)
        redo while (@marker < 0)
        return true
      end
      return false
    end

    #
    # Return +true+ if we can still undo some commands
    # (i.e. the undo list is not empty).
    #
    def canUndo?
      (@undolist.empty? == false)
    end

    #
    # Return +true+ if we can still redo some commands
    # (i.e. the redo list is not empty).
    #
    def canRedo?
      (@redolist.empty? == false)
    end

    #
    # Return +true+ if there is a previously marked
    # state that we can revert to.
    #
    def canRevert?
      (@marker != nil) && (@marker != 0)
    end

    #
    # Return +true+ if currently inside undo or redo operation; this
    # is useful to avoid generating another undo command while inside
    # an undo operation.
    #
    def busy?
      @working
    end

    #
    # Returns the current top level undo command.
    #
    def current
      @undolist.last
    end

    #
    # Return the name of the first available undo command.
    # If no undo command is available, returns +nil+.
    #
    def undoName
      if canUndo?
        current.undoName
      else
        nil
      end
    end

    #
    # Return the name of the first available redo command.
    # If no redo command is available, returns +nil+.
    #
    def redoName
      if canRedo?
        @redolist.last.redoName
      else
        nil
      end
    end

    #
    # Returns the number of undo records.
    #
    def undoCount
      @undolist.size
    end

    #
    # Returns the number of redo records.
    #
    def redoCount
      @redolist.size
    end

    #
    # Returns the total size of undo information.
    #
    def size
      @size
    end
    alias undoSize size

    #
    # Clear the list, and unmark all states.
    # All undo and redo information as well as open command groups are dropped.
    #
    def clear
      @undolist.clear
      @redolist.clear
      @groups.clear
      @marker = nil
      @size = 0
    end

    #
    # Trim undo list down to at most _nc_ commands.
    #
    def trimCount(nc)
      if @undolist.size > nc
        numRemoved = @undolist.size - nc
        @undolist.shift(numRemoved).each { |command| @size -= command.size }
        @marker = nil if (@marker != nil && @marker > @undolist.size)
      end
    end

    #
    # Trim undo list down to at most _size_.
    #
    def trimSize(sz)
      if @size > sz
        # Count the most recent commands that fit into sz
        s = 0
        keep = @undolist.reverse_each.take_while { |command| (s += command.size) <= sz }.size
        @undolist.shift(@undolist.size - keep).each { |command| @size -= command.size }
        @marker = nil if (@marker != nil && @marker > @undolist.size)
      end
    end

    #
    # Mark current state
    #
    def mark
      @marker = 0
    end

    #
    # Unmark undo list
    #
    def unmark
      @marker = nil
    end

    #
    # Return +true+ if the current state was marked, i.e. if the application
    # has returned to the previously marked state. This is never the case
    # between {#begin} and {#end}.
    #
    def marked?
      @groups.empty? && @marker == 0
    end

    def onCmdUndo(sender, sel, ptr) # :nodoc:
      undo
      return 1
    end

    def onUpdUndo(sender, sel, ptr) # :nodoc:
      if canUndo?
        sender.handle(self, Fox.MKUINT(FXWindow::ID_ENABLE, SEL_COMMAND), nil)
      else
        sender.handle(self, Fox.MKUINT(FXWindow::ID_DISABLE, SEL_COMMAND), nil)
      end
      return 1
    end

    def onCmdRedo(sender, sel, ptr) # :nodoc:
      self.redo
      return 1
    end

    def onUpdRedo(sender, sel, ptr) # :nodoc:
      if canRedo?
        sender.handle(self, Fox.MKUINT(FXWindow::ID_ENABLE, SEL_COMMAND), nil)
      else
        sender.handle(self, Fox.MKUINT(FXWindow::ID_DISABLE, SEL_COMMAND), nil)
      end
      return 1
    end

    def onCmdClear(sender, sel, ptr) # :nodoc:
      clear
      return 1
    end

    def onUpdClear(sender, sel, ptr) # :nodoc:
      if canUndo? || canRedo?
        sender.handle(self, Fox.MKUINT(FXWindow::ID_ENABLE, SEL_COMMAND), nil)
      else
        sender.handle(self, Fox.MKUINT(FXWindow::ID_DISABLE, SEL_COMMAND), nil)
      end
      return 1
    end

    def onCmdRevert(sender, sel, ptr) # :nodoc:
      revert
      return 1
    end

    def onUpdRevert(sender, sel, ptr) # :nodoc:
      if canRevert?
        sender.handle(self, Fox.MKUINT(FXWindow::ID_ENABLE, SEL_COMMAND), nil)
      else
        sender.handle(self, Fox.MKUINT(FXWindow::ID_DISABLE, SEL_COMMAND), nil)
      end
      return 1
    end

    def onCmdUndoAll(sender, sel, ptr) # :nodoc:
      undoAll
      return 1
    end

    def onCmdRedoAll(sender, sel, ptr) # :nodoc:
      redoAll
      return 1
    end

    def onUpdUndoCount(sender, sel, ptr) # :nodoc:
      sender.handle(self, Fox.MKUINT(FXWindow::ID_SETINTVALUE, SEL_COMMAND), undoCount)
      return 1
    end

    def onUpdRedoCount(sender, sel, ptr) # :nodoc:
      sender.handle(self, Fox.MKUINT(FXWindow::ID_SETINTVALUE, SEL_COMMAND), redoCount)
      return 1
    end

    private

    # Append a command to the innermost open group or to the undo list
    def append(command)
      if @groups.empty?
        @undolist.push(command)
        @size += command.size
        @marker = @marker + 1 unless @marker.nil?
      else
        @groups.last.undolist.push(command)
      end
    end

    # Set the working flag while executing the block
    def working
      @working = true
      yield
    ensure
      @working = false
    end

    def check_not_working(name)
      raise "FXUndoList##{name}: already working on undo or redo" if @working
    end

    def check_group(name)
      raise "FXUndoList##{name}: no matching call to begin" if @groups.empty?
    end

    def check_no_group(name)
      raise "FXUndoList##{name}: cannot be called inside begin-end block" unless @groups.empty?
    end
  end

  #
  # FXCommand is an "abstract" base class for your application's commands. At a
  # minimum, your concrete subclasses of FXCommand should implement the
  # {#undo} and {#redo} methods. It's recommended to implement {#undoName} and
  # {#redoName} as well.
  #
  class FXCommand
    #
    # Undo this command; this should save enough information for a
    # subsequent redo.
    #
    def undo
      raise NotImplementedError, "#{self.class}##{__method__} is not implemented"
    end

    #
    # Redo this command; this should save enough information for a
    # subsequent undo.
    #
    def redo
      raise NotImplementedError, "#{self.class}##{__method__} is not implemented"
    end

    #
    # Name of the undo command to be shown on a button or menu command;
    # for example, "Undo Delete". The default implementation returns "Undo".
    #
    def undoName
      "Undo"
    end

    #
    # Name of the redo command to be shown on a button or menu command;
    # for example, "Redo Delete". The default implementation returns "Redo".
    #
    def redoName
      "Redo"
    end

    #
    # Returns the size of the information in the undo record, i.e. the
    # number of bytes required to store it in memory. This is only used
    # by the {FXUndoList#trimSize} method, which can be called to reduce
    # the memory use of the undo list to a certain size.
    #
    def size
      0
    end

    #
    # Return +true+ if this command can be merged with previous undo
    # commands. This is useful to combine e.g. multiple consecutive
    # single-character text changes into a single block change.
    # The default implementation returns +false+.
    #
    def canMerge?
      false
    end

    #
    # Called by the undo system to try and merge the new incoming _command_
    # with this command; should return +true+ if merging was possible.
    # The default implementation returns +false+.
    #
    def mergeWith(command)
      false
    end
  end

  #
  # Group of undoable commands. A group may comprise multiple individual
  # actions which together undo (or redo) a larger operation. Even larger
  # operations may be built by nesting multiple undo groups.
  #
  # Groups are filled by {FXUndoList#add} between the calls to {FXUndoList#begin}
  # and {FXUndoList#end}. Subclasses can be used to provide a specific {#undoName}
  # and {#redoName}. If they define +initialize+, they must call +super()+.
  #
  class FXCommandGroup < FXCommand
    attr_reader :undolist # :nodoc:

    #
    # Construct initially empty undo command group
    #
    def initialize
      super
      @undolist = []
      @redolist = []
    end

    #
    # Return +true+ if there are no commands to undo in this group.
    #
    def empty?
      @undolist.empty?
    end

    #
    # Undo whole command group, last command first.
    #
    def undo
      while command = @undolist.pop
        command.undo
        @redolist.push(command)
      end
    end

    #
    # Redo whole command group, in the original order.
    #
    def redo
      while command = @redolist.pop
        command.redo
        @undolist.push(command)
      end
    end

    #
    # Returns the size of the information in all commands of the group.
    #
    def size
      (@undolist + @redolist).sum(&:size)
    end
  end
end
