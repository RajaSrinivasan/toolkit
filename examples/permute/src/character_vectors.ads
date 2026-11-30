with Ada.Containers.Bounded_Vectors;

-- Bounded vector of Character, used as a sequence container for
-- Character_Vector_Permutations.  Capacity is a discriminant of
-- each Vector object and is chosen by the caller.
package Character_Vectors is new Ada.Containers.Bounded_Vectors
  (Index_Type => Positive, Element_Type => Character);
