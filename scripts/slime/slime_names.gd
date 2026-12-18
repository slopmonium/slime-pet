class_name SlimeNames
extends RefCounted
## Names for slimes: a new one gets one of these (none already taken), and
## you can give it any other (clean() tidies what you type).

const MAX := 16  # Letters in a name.

## No names that are also engine class names: the build profile keeps every
## class whose name appears anywhere in the code, strings and comments too
## (build/detect_classes.gd), so one would put that class back in the build.
const POOL: PackedStringArray = [
	"Mochi", "Bean", "Pudding", "Jelly", "Gumdrop", "Wobble", "Bubbles", "Squish",
	"Noodle", "Dumpling", "Biscuit", "Peaches", "Marshmallow", "Pebble", "Blob", "Muffin",
	"Sprout", "Gumball", "Pickle", "Waffle", "Toffee", "Taffy", "Sugarplum", "Cupcake",
	"Jellybean", "Sprinkles", "Nugget", "Tofu", "Boba", "Matcha", "Kiwi", "Mango",
	"Plum", "Cherry", "Berry", "Lychee", "Melon", "Honeydew", "Apricot", "Clementine",
	"Pistachio", "Hazel", "Maple", "Caramel", "Fudge", "Cocoa", "Nutmeg", "Ginger",
	"Cinnamon", "Pretzel", "Crumpet", "Scone", "Bagel", "Brioche", "Churro", "Macaron",
	"Truffle", "Bonbon", "Lollipop", "Licorice", "Butterscotch", "Meringue", "Sorbet", "Gelato",
	"Custard", "Flan", "Tapioca", "Dango", "Onigiri", "Wasabi", "Sushi", "Ramen",
	"Udon", "Gyoza", "Bao", "Wonton", "Pierogi", "Gnocchi", "Ravioli", "Tortellini",
	"Pesto", "Olive", "Basil", "Clover", "Fern", "Moss", "Juniper", "Willow",
	"Acorn", "Pinecone", "Thistle", "Daisy", "Poppy", "Tulip", "Lilac", "Petal",
	"Blossom", "Bluebell", "Buttercup", "Marigold", "Primrose", "Snapdragon", "Sunny", "Breezy",
	"Misty", "Cloudy", "Drizzle", "Puddle", "Splash", "Ripple", "Dewdrop", "Raindrop",
	"Snowflake", "Frosty", "Icicle", "Comet", "Nova", "Starla", "Twinkle", "Glimmer",
	"Sparkle", "Shimmer", "Glow", "Luna", "Moonbeam", "Sunbeam", "Rainbow", "Aurora",
	"Cosmo", "Orbit", "Pixel", "Bitsy", "Gizmo", "Widget", "Sprocket", "Doodle",
	"Scribble", "Squiggle", "Wiggle", "Jiggle", "Giggles", "Chuckles", "Snickers", "Hiccup",
	"Sneezy", "Snooze", "Dozy", "Yawn", "Snuggles", "Cuddles", "Fluff", "Puff",
	"Poof", "Bloop", "Blip", "Boop", "Plop", "Splat", "Squelch", "Gloop",
	"Goober", "Gooey", "Glob", "Dollop", "Drip", "Droplet", "Smoosh", "Squishy",
	"Wobbly", "Bouncy", "Springy", "Boing", "Zoom", "Zippy", "Dash", "Scoot",
	"Skip", "Hop", "Bop", "Pip", "Pippin", "Tiny", "Teeny", "Wee",
	"Smol", "Bitty", "Peanut", "Chickpea", "Lentil", "Edamame", "Sesame", "Poppyseed",
	"Quinoa", "Barley", "Oatmeal", "Granola", "Cornflake", "Popcorn", "Kettle", "Teacup",
	"Teapot", "Saucer", "Spoon", "Ladle", "Whisk", "Sugar", "Honey", "Syrup",
	"Jam", "Marmalade", "Butter", "Cream", "Yogurt", "Milkshake", "Smoothie", "Soda",
	"Fizz", "Pop", "Cola", "Lemonade", "Limeade", "Sherbet", "Slushie", "Popsicle",
	"Sundae", "Parfait", "Tart", "Pie", "Cobbler", "Crumble", "Strudel", "Eclair",
	"Profiterole", "Cannoli", "Baklava", "Halva", "Mochiko", "Yuzu", "Sakura", "Momo",
	"Kumo", "Hoshi", "Tama", "Maru", "Pochi", "Kuma", "Usagi", "Neko",
	"Panda", "Koala", "Otter", "Wombat", "Quokka", "Hamster", "Gerbil", "Bunny",
	"Kitten", "Puppy", "Duckling", "Gosling", "Chick", "Robin", "Wren", "Finch",
	"Sparrow", "Bluejay", "Puffin", "Penguin", "Seal", "Walrus", "Narwhal", "Axolotl",
	"Newt", "Tadpole", "Froggy", "Toad", "Gecko", "Turtle", "Snail", "Slug",
	"Jellyfish", "Starfish", "Seahorse", "Shrimp", "Clam", "Pearl", "Coral", "Kelp",
	"Lagoon", "Bayou", "Brook", "Creek", "Meadow", "Glade", "Dell", "Nook",
	"Cubby", "Pocket", "Locket", "Trinket", "Bauble", "Marble", "Jade", "Opal",
	"Topaz", "Amber", "Ruby", "Sapphire", "Emerald", "Garnet", "Agate", "Quartz",
	"Ziggy", "Zuzu", "Lulu", "Mimi", "Kiki", "Coco", "Fifi", "Gigi",
	"Didi", "Bibi", "Nini", "Pipi", "Titi", "Yoyo", "Bobo", "Momo Jr.",
]


## A name for a new slime, not one of `taken` (case doesn't matter). If
## they're all taken, a name with a number on.
static func pick(taken: PackedStringArray) -> String:
	var used := {}
	for t in taken:
		used[t.to_lower()] = true
	var free := Array(POOL).filter(func(n: String) -> bool: return not used.has(n.to_lower()))
	if not free.is_empty():
		return free.pick_random()
	var base: String = POOL[randi() % POOL.size()]
	var n := 2
	while used.has(("%s %d" % [base, n]).to_lower()):
		n += 1
	return "%s %d" % [base, n]


## What you typed, tidied into a name: no control characters, no spaces at
## the ends or runs of them inside, at most MAX letters. "" if nothing's left.
static func clean(text: String) -> String:
	var out := ""
	var space := false
	for ch in text:
		if ch.unicode_at(0) < 32 or ch.unicode_at(0) == 127:
			continue
		if ch == " " or ch == "\t":
			space = not out.is_empty()
			continue
		if space:
			out += " "
			space = false
		out += ch
	return out.left(MAX)
