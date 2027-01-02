module Fox
  #
  # An FXInputDialog is a simple dialog which is used
  # to obtain a text string, integer, or real number from the user.
  # A "password" mode allows the key-in to remain hidden.
  #
  # ![FXInputDialog](../images/FXInputDialog.png)
  #
  # === Input dialog options
  #
  # +INPUTDIALOG_STRING+:: Ask for a string
  # +INPUTDIALOG_INTEGER+:: Ask for an integer number
  # +INPUTDIALOG_REAL+:: Ask for a real number
  # +INPUTDIALOG_PASSWORD+:: Do not reveal key-in
  #
  class FXInputDialog < FXDialogBox

    # Input string [String]
    attr_accessor :text

    # Number of visible columns of text [Integer]
    attr_accessor :numColumns

    #
    # Construct input dialog box with given caption, icon, and prompt text.
    # If _owner_ is a window, the dialog box will float over that window.
    # If _owner_ is the application, the dialog box will be free-floating.
    #
    def initialize(owner, caption, label, icon=nil, opts=INPUTDIALOG_STRING, x=0, y=0, width=0, height=0) # :yields: theInputDialog
    end

    # Return the input dialog's input string text
    def to_s; text; end

    #
    # Change limits (where _lo_ and _hi_ are numbers).
    #
    def setLimits(lo, hi); end

    #
    # Return limits (a two-element array of floats).
    #
    def getLimits(); end

    # @overload getString(initial, owner, caption, label, ic=nil)
    #   Prompt the user for a string, with the text field initialized
    #   to the specified _initial_ value. Return the input value if the
    #   user clicks *OK*, else return +nil+.
    #
    # @overload getString(initial, app, caption, label, ic=nil)
    #   Prompt for a string, in a free-floating window..
    def self.getString(*args); end

    # @overload getInteger(initial, owner, caption, label, ic=nil, lo=-2147483647, hi=2147483647)
    #   Prompt the user for an integer number, starting from the specified _initial_ value.
    #   Return the input value if the user clicks *OK*, else return +nil+.
    #   The input is constrained between _lo_ and _hi_.
    #
    # @overload getInteger(initial, app, caption, label, ic=nil, lo=-2147483647, hi=2147483647)
    #   Prompt for an integer, in a free-floating window..
    def self.getInteger(*args); end

    # @overload getReal(initial, owner, caption, label, ic=nil, lo=-1.797693134862315e+308, hi=1.797693134862315e+308)
    #   Prompt the user for a real number, starting from the specified _initial_ value.
    #   Return the input value if the user clicks *OK*, else return +nil+.
    #   The input is constrained between _lo_ and _hi_.
    #
    # @overload getReal(initial, app, caption, label, ic=nil, lo=-1.797693134862315e+308, hi=1.797693134862315e+308)
    #   Prompt for a real number, in a free-floating window..
    def self.getReal(*args); end
  end
end

