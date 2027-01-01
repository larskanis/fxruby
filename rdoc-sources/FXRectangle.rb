module Fox
  #
  # Rectangle
  #
  class FXRectangle

    #
    # Upper left corner's x-coordinate [Integer]
    #
    attr_accessor :x

    # Upper left corner's y-coordinate [Integer]
    attr_accessor :y

    # Rectangle width [Integer]
    attr_accessor :w

    # Rectangle height [Integer]
    attr_accessor :h

    # @overload initialize()
    #   Return an uninitialized FXRectangle instance.
    #
    # @overload initialize(xx, yy, ww, hh)
    #   Return an initialized FXRectangle instance.
    #
    #   ==== Parameters:
    #
    #   +xx+:: upper left corner's initial x-coordinate [Integer]
    #   +yy+:: upper left corner's initial y-coordinate [Integer]
    #   +ww+:: initial width [Integer]
    #   +hh+:: initial height [Integer]
    #
    # @overload initialize(p, s)
    #   Return an initialized FXRectangle instance.
    #
    #   ==== Parameters:
    #
    #   +p+:: upper left corner's initial position [FXPoint]
    #   +s+:: initial size {FXSize}
    #
    # @overload initialize(topleft, bottomright)
    #   Return an initialized FXRectangle instance.
    #
    #   ==== Parameters:
    #
    #   +topleft+:: upper left corner's initial position [FXPoint]
    #   +bottomright+:: bottom right corner's initial position [FXPoint]
    def initialize(*args); end

    # @overload contains?(p)
    #   Return true if _p_ (an FXPoint instance) is contained within this rectangle.
    #
    # @overload contains?(xx, yy)
    #   Return true if the point at (_xx_, _yy_) is contained within this rectangle.
    #
    # @overload contains?(r)
    #   Return true if _r_ (another FXRectangle instance) is properly contained within
    #   this rectangle.
    def contains?(*args); end

    # @overload move!(p)
    #   Shift each of the rectangle's corners by the amount _p_ (an FXPoint
    #   instance) and return a reference to the rectangle.
    #
    # @overload move!(dx, dy)
    #   Shift each of the rectangle's corners by the amount (_dx_, _dy_)
    #   and return a reference to the rectangle.
    def move!(*args); end

    # @overload grow!(margin)
    #   Grow the rectangle by some amount and return a reference to the rectangle.
    #
    #   ==== Parameters:
    #
    #   +margin+:: number of units to grow on each side [Integer]
    #
    # @overload grow!(hormargin, vermargin)
    #   Grow the rectangle by some amount and return a reference to the rectangle.
    #
    #   ==== Parameters:
    #
    #   +hormargin+:: number of units to grow on the left and right sides [Integer]
    #   +vermargin+:: number of units to grow on the top and bottom sides [Integer]
    #
    # @overload grow!(leftmargin, rightmargin, topmargin, bottommargin)
    #   Grow the rectangle by some amount and return a reference to the rectangle.
    #
    #   ==== Parameters:
    #
    #   +leftmargin+:: number of units to grow on the left side [Integer]
    #   +rightmargin+:: number of units to grow on the right side [Integer]
    #   +topmargin+:: number of units to grow on the top side [Integer]
    #   +bottommargin+:: number of units to grow on the bottom side [Integer]
    def grow!(*args); end

    # @overload shrink!(margin)
    #   Shrink the rectangle by _margin_ units, and return a reference to the rectangle.
    #
    #   ==== Parameters:
    #
    #   +margin+:: number of units to shrink on each side [Integer]
    #
    # @overload shrink!(hormargin, vermargin)
    #   Shrink the rectangle by some amount, and return a reference to the rectangle.
    #
    #   ==== Parameters:
    #
    #   +hormargin+:: number of units to shrink on the left and right sides [Integer]
    #   +vermargin+:: number of units to shrink on the top and bottom sides [Integer]
    #
    # @overload shrink!(leftmargin, rightmargin, topmargin, bottommargin)
    #   Shrink the rectangle by some amount, and return a reference to the rectangle.
    #
    #   ==== Parameters:
    #
    #   +leftmargin+:: number of units to shrink on the left side [Integer]
    #   +rightmargin+:: number of units to shrink on the right side [Integer]
    #   +topmargin+:: number of units to shrink on the top side [Integer]
    #   +bottommargin+:: number of units to shrink on the bottom side [Integer]
    def shrink!(*args); end
  end
end

