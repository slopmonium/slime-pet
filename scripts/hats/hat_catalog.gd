class_name HatCatalog
extends RefCounted
## Every hat there is, in the order the shop shows them.


## A fresh design for each hat.
static func all() -> Array[HatDesign]:
	return [CowboyHat.new(), TopHat.new(), WitchHat.new(), PaleWitchHat.new(), Sprout.new(), PartyHat.new(), RoyalCrown.new(), Beanie.new(), PropellerCap.new()]


## The design for `id`, or null (no hat, or one this version doesn't have).
static func make(id: String) -> HatDesign:
	if id.is_empty():
		return null
	for d in all():
		if d.id == id:
			return d
	return null
