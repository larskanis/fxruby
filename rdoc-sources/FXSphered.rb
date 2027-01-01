module Fox
  #
  # Spherical bounds
  #
  class FXSphered
    # Sphere center {FXVec3d}
    attr_accessor :center

    # Sphere radius [Float]
    attr_accessor :radius

    # @overload initialize()
    #   Default constructor
    #
    # @overload initialize(otherSphere)
    #   Copy constructor
    #
    # @overload initialize(cen, rad=0.0)
    #   Initialize from center and radius
    #
    # @overload initialize(x, y, z, rad=0.0)
    #   Initialize from center (_x_, _y_, _z_) and radius (_rad_).
    #
    # @overload initialize(bounds)
    #   Initialize sphere to fully contain the given bounding box (an {FXRanged} instance).
    def initialize(*args); end

    # Return the diameter of this sphere.
    def diameter; end

    # Return +true+ if this sphere is empty (i.e. has zero radius).
    def empty?; end

    # @overload contains?(x, y, z)
    #   Return +true+ if this sphere contains the point at (_x_, _y_, _z_).
    #
    # @overload contains?(p)
    #   Return +true+ if this sphere contains the point _p_ (an {FXVec3d} instance).
    #
    # @overload contains?(box)
    #   Return +true+ if this sphere properly contains _box_ (an {FXRanged} instance).
    #
    # @overload contains?(sphere)
    #   Return +true+ if this sphere properly contains _sphere_ (another FXSphered instance).
    def contains?(*args); end

    # @overload include!(x, y, z)
    #   Include the point (_x_, _y_, _z_) and return a reference to self.
    #
    # @overload include!(p)
    #   Include the point _p_ (an {FXVec3d} instance) and return a reference to self.
    #
    # @overload include!(box)
    #   Include the range _box_ (an {FXRanged} instance) into this sphere and return self.
    #
    # @overload include!(sphere)
    #   Include the sphere _sphere_ (an FXSphered instance) into this sphere and return self.
    def include!(*args); end

    # @overload includeInRadius!(x, y, z)
    #   Expand radius to include point and return a reference to self.
    #
    # @overload includeInRadius!(p)
    #   Expand radius to include point (an {FXVec3d} instance) and return a reference to self.
    #
    # @overload includeInRadius!(box)
    #   Expand radius to include box (an {FXRanged} instance) and return a reference to self.
    #
    # @overload includeInRadius!(sphere)
    #   Expand radius to include sphere (an FXSphered instance) and return self.
    def includeInRadius!(*args); end

    # Intersect this sphere with the plane <em>ax+by+cz+w</em> and return -1, 0 or +1.
    # Here, _plane_ is an {FXVec4d} instance describing the plane.
    def intersect(plane); end

    # Return +true+ if this sphere intersects the ray between points _u_ and _v_
    # (both {FXVec3d} instances).
    def intersects?(u, v); end

    # @overload overlaps?(box)
    #   Return +true+ if this sphere overlaps with _box_ (an {FXRanged} instance).
    #
    # @overload overlaps?(sphere)
    #   Return +true+ if this sphere overlaps with another sphere.
    def overlaps?(*args); end
  end
end
