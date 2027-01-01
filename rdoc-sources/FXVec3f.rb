module Fox
  class FXVec3f

    attr_accessor :x
    attr_accessor :y
    attr_accessor :z

    # @overload initialize()
    #   Return an FXVec3f instance with _x_, _y_ and _z_ initialized to zeroes.
    #
    # @overload initialize(xx, yy, zz=1.0)
    #   Return an FXVec3f instance initialized with specified component values.
    def initialize(*args); end

    #
    # Returns the element at _index_, where _index_ is 0, 1 or 2.
    # Raises IndexError if _index_ is out of range.
    #
    def [](index); end

    #
    # Set the element at _index_ to _value_ and return _value_.
    # Raises IndexError if _index_ is out of range.
    #
    def []=(index, value); end

    # Returns a new FXVec3f instance which is the negation of this one.
    def -@(); end

    #
    # Returns a new FXVec3f instance obtained by memberwise
    # addition of the _other_ FXVec3f instance with this
    # one.
    #
    def +(other); end

    #
    # Returns a new FXVec3f instance obtained by memberwise
    # subtraction of the _other_ FXVec3f instance from this
    # one.
    #
    def -(other); end

    #
    # Returns a new FXVec3f instance obtained by memberwise
    # multiplication of this vector's elements by the scalar
    # _n_.
    #
    def *(n); end

    #
    # Returns a new FXVec3f instance obtained by memberwise
    # division of this vector's elements by the scalar
    # _n_.
    # Raises ZeroDivisionError if _n_ is identically zero.
    #
    def /(n); end

    #
    # Returns the dot (scalar) product of this vector and _other_.
    #
    def dot(other); end

    # Return the cross product of this vector and _other_.
    def cross(other); end

    # Return +true+ if this vector is equal to _other_.
    def ==(other); end

    #
    # Return the square of the length of this vector.
    #
    def length2; end

    #
    # Return the length (magnitude) of this vector.
    #
    def length; end

    #
    # Clamp the values of this vector between limits _lo_ and _hi_.
    #
    def clamp(lo, hi); end

    #
    # Return a new FXVec3f instance which is a normalized version
    # of this one.
    #
    def normalize; end

    #
    # Return a new FXVec3f instance which is the lesser of this
    # vector and _other_.
    #
    def lo(other); end

    #
    # Return a new FXVec3f instance which is the greater of this
    # vector and _other_.
    #
    def hi(other); end

    # @overload normal(a, b, c)
    #   Compute normal vector from points _a_, _b_ and _c_ (each of which is
    #   an FXVec3f instance).
    #
    # @overload normal(a, b, c, d)
    #   Compute approximate normal from four points _a_, _b_, _c_ and _d_.
    def self.normal(*args); end
  end
end

