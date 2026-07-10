import '../models/outfit_data.dart';

/// All 143 outfit templates organized by category.
///
/// Category design covers two axes so users can try on clothes in ANY style:
/// - Occasion: Date Night, Work & Office, Everyday, Night Out, Events,
///   Vacation, Winter, Sport.
/// - Aesthetic: Trending (viral internet aesthetics), Streetwear.
/// Plus two dedicated men's rows (mirrors HairAI's gendered categories).
const Map<String, List<OutfitData>> outfitCatalog = {
  'Trending': _trending,
  'Date Night': _dateNight,
  'Work & Office': _workOffice,
  'Everyday Casual': _everydayCasual,
  'Night Out': _nightOut,
  'Dresses & Events': _dressesEvents,
  'Vacation & Summer': _vacationSummer,
  'Streetwear': _streetwear,
  'Sport & Athleisure': _sportAthleisure,
  'Cozy & Winter': _cozyWinter,
  'Men Casual': _menCasual,
  'Men Sharp': _menSharp,
};

/// Quick access to category names in display order.
const List<String> outfitCategories = [
  'Trending',
  'Date Night',
  'Work & Office',
  'Everyday Casual',
  'Night Out',
  'Dresses & Events',
  'Vacation & Summer',
  'Streetwear',
  'Sport & Athleisure',
  'Cozy & Winter',
  'Men Casual',
  'Men Sharp',
];

// ---------------------------------------------------------------------------
// Trending (15) — viral internet aesthetics
// ---------------------------------------------------------------------------
const List<OutfitData> _trending = [
  OutfitData(
    name: 'Old Money',
    category: 'Trending',
    previewImage: 'assets/icons/catalog/trending-old-money.webp',
    prompt:
        'an old money aesthetic outfit: a cream cable-knit sweater draped over the shoulders of a crisp white button-down, tailored beige pleated trousers, brown leather loafers, a slim gold watch, quiet understated luxury',
  ),
  OutfitData(
    name: 'Quiet Luxury',
    category: 'Trending',
    previewImage: 'assets/icons/catalog/trending-quiet-luxury.webp',
    prompt:
        'a quiet luxury outfit: an oversized camel wool blazer over a fine ivory silk blouse, wide-leg charcoal trousers with a sharp crease, pointed leather flats, no visible logos, immaculate minimal tailoring in neutral tones',
  ),
  OutfitData(
    name: 'Clean Girl',
    category: 'Trending',
    previewImage: 'assets/icons/catalog/trending-clean-girl.webp',
    prompt:
        'a clean girl aesthetic outfit: a fitted white ribbed tank tucked into high-waisted straight-leg light-wash jeans, a beige oversized blazer, minimal gold hoop earrings, white low-profile sneakers, fresh effortless polish',
  ),
  OutfitData(
    name: 'Office Siren',
    category: 'Trending',
    previewImage: 'assets/icons/catalog/trending-office-siren.webp',
    prompt:
        'an office siren outfit: a fitted charcoal pencil skirt with a tucked-in slim black turtleneck, sheer black tights, pointed stiletto pumps, thin rectangular glasses vibe, sleek 90s corporate glamour',
  ),
  OutfitData(
    name: 'Mob Wife',
    category: 'Trending',
    previewImage: 'assets/icons/catalog/trending-mob-wife.webp',
    prompt:
        'a mob wife aesthetic outfit: a dramatic black faux-fur coat over a fitted black slip dress, gold statement jewelry, oversized black sunglasses energy, leopard-print silk scarf accent, bold maximalist glamour',
  ),
  OutfitData(
    name: 'Coquette',
    category: 'Trending',
    previewImage: 'assets/icons/catalog/trending-coquette.webp',
    prompt:
        'a coquette aesthetic outfit: a soft pink satin cami with delicate lace trim, a white pleated mini skirt, sheer white knee socks with mary-jane flats, a silk ribbon bow accent, hyper-feminine romantic styling',
  ),
  OutfitData(
    name: 'Dark Academia',
    category: 'Trending',
    previewImage: 'assets/icons/catalog/trending-dark-academia.webp',
    prompt:
        'a dark academia outfit: a brown herringbone tweed blazer over a cream turtleneck, dark pleated wool trousers, polished oxford shoes, a vintage leather satchel feel, scholarly moody autumn palette',
  ),
  OutfitData(
    name: 'Y2K',
    category: 'Trending',
    previewImage: 'assets/icons/catalog/trending-y2k.webp',
    prompt:
        'a Y2K outfit: low-rise flared blue jeans with a rhinestone-detail baby tee, a cropped denim jacket, a shoulder baguette bag, chunky platform sneakers, playful 2000s pop styling',
  ),
  OutfitData(
    name: 'Gorpcore',
    category: 'Trending',
    previewImage: 'assets/icons/catalog/trending-gorpcore.webp',
    prompt:
        'a gorpcore outfit: a bright color-blocked technical shell jacket over a fleece mid-layer, tapered olive hiking pants with a utility belt, trail-running sneakers, outdoorsy technical urban style',
  ),
  OutfitData(
    name: 'Balletcore',
    category: 'Trending',
    previewImage: 'assets/icons/catalog/trending-balletcore.webp',
    prompt:
        'a balletcore outfit: a blush pink wrap knit cardigan over a white bodysuit, a flowing tulle midi skirt in soft pink, ballet flats with ankle ribbons, delicate dancer-inspired styling in soft pastels',
  ),
  OutfitData(
    name: 'Coastal Grandma',
    category: 'Trending',
    previewImage: 'assets/icons/catalog/trending-coastal-grandma.webp',
    prompt:
        'a coastal grandmother outfit: an oversized white linen shirt loosely tucked into relaxed cream linen trousers, a light striped cotton sweater over the shoulders, woven espadrilles, breezy seaside neutrals',
  ),
  OutfitData(
    name: 'Indie Sleaze',
    category: 'Trending',
    previewImage: 'assets/icons/catalog/trending-indie-sleaze.webp',
    prompt:
        'an indie sleaze outfit: a vintage band tee under an open oversized leather jacket, ripped black skinny jeans, scuffed ankle boots, layered thrifted necklaces, deliberately undone 2010s indie party style',
  ),
  OutfitData(
    name: 'Cottagecore',
    category: 'Trending',
    previewImage: 'assets/icons/catalog/trending-cottagecore.webp',
    prompt:
        'a cottagecore outfit: a flowy floral-print prairie midi dress with puff sleeves and a square neckline, a knitted cream cardigan, brown leather ankle boots, soft romantic countryside styling',
  ),
  OutfitData(
    name: 'Soft Grunge',
    category: 'Trending',
    previewImage: 'assets/icons/catalog/trending-soft-grunge.webp',
    prompt:
        'a soft grunge outfit: an oversized plaid flannel shirt open over a graphic tee, a black slip skirt with black tights, chunky combat boots, layered chokers, moody 90s grunge with a soft edge',
  ),
  OutfitData(
    name: "'90s Minimal",
    category: 'Trending',
    previewImage: 'assets/icons/catalog/trending-90s-minimal.webp',
    prompt:
        'a 90s minimalism outfit: a slinky charcoal spaghetti-strap slip dress with a simple white tee layered underneath, minimal black leather sandals, one thin silver necklace, clean understated 90s lines',
  ),
];

// ---------------------------------------------------------------------------
// Date Night (12)
// ---------------------------------------------------------------------------
const List<OutfitData> _dateNight = [
  OutfitData(
    name: 'Little Black Dress',
    category: 'Date Night',
    previewImage: 'assets/icons/catalog/date-little-black-dress.webp',
    prompt:
        'a classic little black dress: a fitted knee-length black dress with a subtle scoop neckline, black strappy heels, delicate gold pendant necklace, timeless date-night elegance',
  ),
  OutfitData(
    name: 'Slip Dress & Heels',
    category: 'Date Night',
    previewImage: 'assets/icons/catalog/date-slip-dress.webp',
    prompt:
        'a champagne silk slip dress with a cowl neckline falling to mid-calf, strappy nude stiletto heels, thin layered gold necklaces, sleek and effortlessly sensual',
  ),
  OutfitData(
    name: 'Red Dress',
    category: 'Date Night',
    previewImage: 'assets/icons/catalog/date-red-dress.webp',
    prompt:
        'a striking cherry-red midi dress with a wrap silhouette and a leg slit, black heeled sandals, minimal jewelry so the color leads, confident romantic statement',
  ),
  OutfitData(
    name: 'Satin Cami & Jeans',
    category: 'Date Night',
    previewImage: 'assets/icons/catalog/date-satin-cami-jeans.webp',
    prompt:
        'an ivory satin camisole with delicate straps tucked into dark high-waisted straight-leg jeans, black pointed heels, a slim clutch feel, dressed-up-casual date balance',
  ),
  OutfitData(
    name: 'Leather Jacket Date',
    category: 'Date Night',
    previewImage: 'assets/icons/catalog/date-leather-jacket.webp',
    prompt:
        'a black fitted leather moto jacket over a silky black cami, coated black skinny jeans, heeled ankle boots, edgy-romantic evening look',
  ),
  OutfitData(
    name: 'Wrap Dress',
    category: 'Date Night',
    previewImage: 'assets/icons/catalog/date-wrap-dress.webp',
    prompt:
        'a deep emerald wrap dress with a flattering v-neckline and flowy knee-length skirt, nude block heels, small gold hoops, universally flattering date classic',
  ),
  OutfitData(
    name: 'Bodycon Midi',
    category: 'Date Night',
    previewImage: 'assets/icons/catalog/date-bodycon-midi.webp',
    prompt:
        'a fitted ribbed-knit bodycon midi dress in chocolate brown with a high neckline and long sleeves, minimal strappy heels, sleek figure-hugging sophistication',
  ),
  OutfitData(
    name: 'Blazer & Slip Skirt',
    category: 'Date Night',
    previewImage: 'assets/icons/catalog/date-blazer-slip-skirt.webp',
    prompt:
        'an oversized black blazer over a bias-cut champagne satin slip skirt, a fitted black bodysuit, strappy heels, borrowed-from-the-boys contrast with silky femininity',
  ),
  OutfitData(
    name: 'Corset & Trousers',
    category: 'Date Night',
    previewImage: 'assets/icons/catalog/date-corset-trousers.webp',
    prompt:
        'a structured black corset top paired with high-waisted wide-leg cream trousers, pointed heels, gold ear stack, modern going-out tailoring',
  ),
  OutfitData(
    name: 'Sundress Date',
    category: 'Date Night',
    previewImage: 'assets/icons/catalog/date-sundress.webp',
    prompt:
        'a flowy white sundress with thin straps and a smocked bodice ending above the knee, tan strappy flat sandals, dainty layered necklaces, daytime date freshness',
  ),
  OutfitData(
    name: 'All-Black Chic',
    category: 'Date Night',
    previewImage: 'assets/icons/catalog/date-all-black.webp',
    prompt:
        'an all-black evening outfit: a fitted black turtleneck bodysuit tucked into a black satin midi skirt, black heeled boots, silver jewelry, sleek monochrome mystery',
  ),
  OutfitData(
    name: 'Knit Dress',
    category: 'Date Night',
    previewImage: 'assets/icons/catalog/date-knit-dress.webp',
    prompt:
        'a soft beige sweater dress hitting mid-thigh with a relaxed turtleneck, knee-high brown suede boots, gold accents, cozy but alluring autumn date look',
  ),
];

// ---------------------------------------------------------------------------
// Work & Office (12)
// ---------------------------------------------------------------------------
const List<OutfitData> _workOffice = [
  OutfitData(
    name: 'Power Suit',
    category: 'Work & Office',
    previewImage: 'assets/icons/catalog/work-power-suit.webp',
    prompt:
        'a sharply tailored navy power suit: a structured single-breasted blazer with matching straight-leg trousers, a white silk blouse, pointed nude pumps, commanding boardroom presence',
  ),
  OutfitData(
    name: 'Blazer & Trousers',
    category: 'Work & Office',
    previewImage: 'assets/icons/catalog/work-blazer-trousers.webp',
    prompt:
        'an oversized checked grey blazer over a fitted black knit top, high-waisted black cigarette trousers, black loafers, smart contemporary office styling',
  ),
  OutfitData(
    name: 'Pencil Skirt Set',
    category: 'Work & Office',
    previewImage: 'assets/icons/catalog/work-pencil-skirt.webp',
    prompt:
        'a classic charcoal pencil skirt falling just below the knee with a tucked pale-blue button-down shirt, skin-tone tights, black kitten heels, polished traditional office elegance',
  ),
  OutfitData(
    name: 'Business Casual',
    category: 'Work & Office',
    previewImage: 'assets/icons/catalog/work-business-casual.webp',
    prompt:
        'a business casual outfit: a fine-knit camel sweater tucked into pressed dark-wash straight jeans, a longline neutral cardigan-coat, white leather sneakers, relaxed professional polish',
  ),
  OutfitData(
    name: 'Sheath Dress',
    category: 'Work & Office',
    previewImage: 'assets/icons/catalog/work-sheath-dress.webp',
    prompt:
        'a sleeveless structured sheath dress in deep burgundy hitting at the knee, a slim black belt, black pumps, streamlined one-piece workday confidence',
  ),
  OutfitData(
    name: 'Turtleneck & Blazer',
    category: 'Work & Office',
    previewImage: 'assets/icons/catalog/work-turtleneck-blazer.webp',
    prompt:
        'a slim black turtleneck under a camel wool blazer, cream wide-leg trousers, gold minimal jewelry, leather pointed flats, creative-director energy',
  ),
  OutfitData(
    name: 'Monochrome Suit',
    category: 'Work & Office',
    previewImage: 'assets/icons/catalog/work-monochrome-suit.webp',
    prompt:
        'an all-cream monochrome suit: a relaxed-fit blazer and matching pleated trousers with a tonal silk shell top, nude heels, elevated tonal dressing',
  ),
  OutfitData(
    name: 'Tweed Set',
    category: 'Work & Office',
    previewImage: 'assets/icons/catalog/work-tweed-set.webp',
    prompt:
        'a bouclé tweed jacket in soft pink with a matching a-line mini skirt, a white blouse, ballet flats, pearl accents, polished parisian office charm',
  ),
  OutfitData(
    name: 'Shirt Dress',
    category: 'Work & Office',
    previewImage: 'assets/icons/catalog/work-shirt-dress.webp',
    prompt:
        'a crisp light-blue cotton shirt dress belted at the waist falling below the knee, tan leather loafers, structured tote-bag energy, effortless smart daywear',
  ),
  OutfitData(
    name: 'Wide-Leg Trousers',
    category: 'Work & Office',
    previewImage: 'assets/icons/catalog/work-wide-leg.webp',
    prompt:
        'high-waisted flowing wide-leg trousers in forest green with a tucked ivory satin blouse, slim gold belt, pointed heels, elongating modern silhouette',
  ),
  OutfitData(
    name: 'Knit Vest Layers',
    category: 'Work & Office',
    previewImage: 'assets/icons/catalog/work-knit-vest.webp',
    prompt:
        'a preppy layered look: a v-neck knitted vest in muted grey over a white oversized shirt, pleated navy trousers, loafers, smart academic layering',
  ),
  OutfitData(
    name: 'Silk Blouse & Slacks',
    category: 'Work & Office',
    previewImage: 'assets/icons/catalog/work-silk-blouse.webp',
    prompt:
        'a champagne silk blouse with covered buttons tucked into tailored black slacks, a thin leather belt, black heeled mules, quietly luxurious 9-to-5 style',
  ),
];

// ---------------------------------------------------------------------------
// Everyday Casual (12)
// ---------------------------------------------------------------------------
const List<OutfitData> _everydayCasual = [
  OutfitData(
    name: 'Jeans & White Tee',
    category: 'Everyday Casual',
    previewImage: 'assets/icons/catalog/casual-jeans-white-tee.webp',
    prompt:
        'the timeless classic: a perfectly fitted white crew-neck tee tucked loosely into medium-wash straight-leg jeans, white sneakers, a simple leather belt, effortless everyday uniform',
  ),
  OutfitData(
    name: 'Oversized Hoodie',
    category: 'Everyday Casual',
    previewImage: 'assets/icons/catalog/casual-oversized-hoodie.webp',
    prompt:
        'an oversized heather-grey hoodie with black fitted leggings, chunky white sneakers, crew socks showing, a claw-clip kind of day, comfy off-duty style',
  ),
  OutfitData(
    name: 'Denim Jacket Fit',
    category: 'Everyday Casual',
    previewImage: 'assets/icons/catalog/casual-denim-jacket.webp',
    prompt:
        'a classic mid-blue denim jacket over a striped breton tee, black slim jeans, white low-top sneakers, easy weekend layering',
  ),
  OutfitData(
    name: 'Mom Jeans & Crop',
    category: 'Everyday Casual',
    previewImage: 'assets/icons/catalog/casual-mom-jeans.webp',
    prompt:
        'high-waisted light-wash mom jeans with a fitted black cropped tee, retro gazelle-style suede sneakers, gold hoops, relaxed vintage-inspired daily wear',
  ),
  OutfitData(
    name: 'Flannel & Jeans',
    category: 'Everyday Casual',
    previewImage: 'assets/icons/catalog/casual-flannel.webp',
    prompt:
        'an open red-and-black plaid flannel over a white tee, relaxed dark jeans cuffed at the ankle, tan work boots, laid-back weekend comfort',
  ),
  OutfitData(
    name: 'Midi Skirt Casual',
    category: 'Everyday Casual',
    previewImage: 'assets/icons/catalog/casual-midi-skirt.webp',
    prompt:
        'a flowy pleated midi skirt in sage green with a tucked white fitted tee and a denim jacket tied at the waist, white sneakers, soft casual femininity',
  ),
  OutfitData(
    name: 'Linen Set',
    category: 'Everyday Casual',
    previewImage: 'assets/icons/catalog/casual-linen-set.webp',
    prompt:
        'a relaxed matching linen set in oatmeal: a short-sleeve camp-collar shirt and drawstring wide-leg pants, leather slide sandals, breathable easy elegance',
  ),
  OutfitData(
    name: 'Cargo & Tank',
    category: 'Everyday Casual',
    previewImage: 'assets/icons/catalog/casual-cargo-tank.webp',
    prompt:
        'low-slung olive cargo pants with a fitted white ribbed tank, a zip hoodie tied around the waist, retro sneakers, utilitarian casual cool',
  ),
  OutfitData(
    name: 'Sweater & Leggings',
    category: 'Everyday Casual',
    previewImage: 'assets/icons/catalog/casual-sweater-leggings.webp',
    prompt:
        'an oversized chunky cream knit sweater over black high-waisted leggings, tan suede ankle boots, cozy errand-day comfort with polish',
  ),
  OutfitData(
    name: 'Overalls',
    category: 'Everyday Casual',
    previewImage: 'assets/icons/catalog/casual-overalls.webp',
    prompt:
        'relaxed medium-wash denim overalls over a fitted striped long-sleeve tee, white canvas sneakers, playful practical everyday charm',
  ),
  OutfitData(
    name: 'Graphic Tee Fit',
    category: 'Everyday Casual',
    previewImage: 'assets/icons/catalog/casual-graphic-tee.webp',
    prompt:
        'a vintage-wash graphic band tee half-tucked into straight-leg jeans, a flannel shirt tied at the waist, canvas high-top sneakers, effortless casual character',
  ),
  OutfitData(
    name: 'Trench & Jeans',
    category: 'Everyday Casual',
    previewImage: 'assets/icons/catalog/casual-trench.webp',
    prompt:
        'a classic beige trench coat open over a white tee and straight-leg blue jeans, white leather sneakers, timeless throw-on-and-go sophistication',
  ),
];

// ---------------------------------------------------------------------------
// Night Out (12)
// ---------------------------------------------------------------------------
const List<OutfitData> _nightOut = [
  OutfitData(
    name: 'Sequin Mini',
    category: 'Night Out',
    previewImage: 'assets/icons/catalog/night-sequin-mini.webp',
    prompt:
        'a dazzling silver sequin mini dress with thin straps, strappy metallic heels, a sleek clutch feel, full sparkle party energy',
  ),
  OutfitData(
    name: 'Metallic Dress',
    category: 'Night Out',
    previewImage: 'assets/icons/catalog/night-metallic-dress.webp',
    prompt:
        'a liquid-metal gold slip dress skimming the body to mid-thigh, clear strappy heels, minimal jewelry to let the shine lead, molten glamour',
  ),
  OutfitData(
    name: 'Cut-Out Dress',
    category: 'Night Out',
    previewImage: 'assets/icons/catalog/night-cutout-dress.webp',
    prompt:
        'a fitted black midi dress with a daring waist cut-out detail, strappy black stilettos, sleek modern going-out edge',
  ),
  OutfitData(
    name: 'Leather Pants Night',
    category: 'Night Out',
    previewImage: 'assets/icons/catalog/night-leather-pants.webp',
    prompt:
        'high-waisted black faux-leather straight-leg pants with a shimmery halter top, pointed heels, bold earrings, sleek after-dark confidence',
  ),
  OutfitData(
    name: 'Sparkly Top & Jeans',
    category: 'Night Out',
    previewImage: 'assets/icons/catalog/night-sparkly-top.webp',
    prompt:
        'a glittering embellished going-out top with high-waisted dark skinny jeans, heeled ankle boots, the perfect jeans-and-a-nice-top formula',
  ),
  OutfitData(
    name: 'Halter & Wide-Legs',
    category: 'Night Out',
    previewImage: 'assets/icons/catalog/night-halter-wide-leg.webp',
    prompt:
        'a backless black halter top with flowing high-waisted white wide-leg trousers, strappy heels, statement gold earrings, elegant nightlife drama',
  ),
  OutfitData(
    name: 'Velvet Dress',
    category: 'Night Out',
    previewImage: 'assets/icons/catalog/night-velvet-dress.webp',
    prompt:
        'a deep wine-red crushed velvet mini dress with long sleeves and a square neckline, black tights and heeled boots, rich luxe evening texture',
  ),
  OutfitData(
    name: 'Mesh Layer Look',
    category: 'Night Out',
    previewImage: 'assets/icons/catalog/night-mesh-layer.webp',
    prompt:
        'a sheer black mesh long-sleeve top layered over a black bralette, high-waisted cargo-style black pants, chunky boots, edgy club-ready layering',
  ),
  OutfitData(
    name: 'Tube Top Party',
    category: 'Night Out',
    previewImage: 'assets/icons/catalog/night-tube-top.webp',
    prompt:
        'a satin emerald tube top with a high-waisted black mini skirt, strappy heels, body chain shimmer, playful dance-floor ready look',
  ),
  OutfitData(
    name: 'Backless Dress',
    category: 'Night Out',
    previewImage: 'assets/icons/catalog/night-backless-dress.webp',
    prompt:
        'a slinky midnight-blue dress with a dramatic open back and cowl front, delicate ankle-strap heels, understated front with a showstopper exit',
  ),
  OutfitData(
    name: 'Co-ord Party Set',
    category: 'Night Out',
    previewImage: 'assets/icons/catalog/night-coord-set.webp',
    prompt:
        'a matching shimmer co-ord: a fitted long-sleeve crop top and high-waisted flared pants in iridescent lilac, platform heels, coordinated party polish',
  ),
  OutfitData(
    name: 'Faux Fur Glam',
    category: 'Night Out',
    previewImage: 'assets/icons/catalog/night-faux-fur.webp',
    prompt:
        'a cropped white faux-fur jacket over a black satin mini dress, sparkly heels, old-hollywood-meets-modern party glamour',
  ),
];

// ---------------------------------------------------------------------------
// Dresses & Events (12)
// ---------------------------------------------------------------------------
const List<OutfitData> _dressesEvents = [
  OutfitData(
    name: 'Wedding Guest',
    category: 'Dresses & Events',
    previewImage: 'assets/icons/catalog/event-wedding-guest.webp',
    prompt:
        'a wedding guest outfit: a flowy floral-print midi dress in dusty blue with flutter sleeves, nude block heels, delicate drop earrings, celebratory daytime elegance',
  ),
  OutfitData(
    name: 'Cocktail Dress',
    category: 'Dresses & Events',
    previewImage: 'assets/icons/catalog/event-cocktail-dress.webp',
    prompt:
        'a sophisticated navy cocktail dress with an asymmetric one-shoulder neckline hitting above the knee, silver strappy heels, refined evening-event polish',
  ),
  OutfitData(
    name: 'Black Tie Gown',
    category: 'Dresses & Events',
    previewImage: 'assets/icons/catalog/event-black-tie-gown.webp',
    prompt:
        'a floor-length black-tie gown in deep emerald satin with a sweetheart neckline and subtle train, elegant updo energy, statement earrings, red-carpet formality',
  ),
  OutfitData(
    name: 'Garden Party',
    category: 'Dresses & Events',
    previewImage: 'assets/icons/catalog/event-garden-party.webp',
    prompt:
        'a garden party outfit: a soft yellow tea-length dress with a delicate floral print and wrap bodice, woven wedge sandals, a sunhat feel, romantic outdoor charm',
  ),
  OutfitData(
    name: 'Maxi Elegant',
    category: 'Dresses & Events',
    previewImage: 'assets/icons/catalog/event-maxi-elegant.webp',
    prompt:
        'an elegant flowing maxi dress in terracotta with a v-neck and empire waist, gold flat sandals, effortless grecian grace',
  ),
  OutfitData(
    name: 'Tulle Midi',
    category: 'Dresses & Events',
    previewImage: 'assets/icons/catalog/event-tulle-midi.webp',
    prompt:
        'a whimsical blush tulle midi skirt with a fitted black off-shoulder top, pointed heels, ballerina-inspired event drama',
  ),
  OutfitData(
    name: 'Satin Gown',
    category: 'Dresses & Events',
    previewImage: 'assets/icons/catalog/event-satin-gown.webp',
    prompt:
        'a bias-cut champagne satin gown with cowl neckline and open back, liquid drape to the floor, minimal diamond-look jewelry, understated formal luxury',
  ),
  OutfitData(
    name: 'Off-Shoulder Formal',
    category: 'Dresses & Events',
    previewImage: 'assets/icons/catalog/event-off-shoulder.webp',
    prompt:
        'an off-the-shoulder fitted midi dress in rich burgundy with ruched detailing, black heels, romantic neckline-framing formality',
  ),
  OutfitData(
    name: 'Lace Dress',
    category: 'Dresses & Events',
    previewImage: 'assets/icons/catalog/event-lace-dress.webp',
    prompt:
        'a delicate white lace a-line dress with scalloped edges and sheer sleeves, nude pumps, refined feminine detail for daytime celebrations',
  ),
  OutfitData(
    name: 'Pastel Formal',
    category: 'Dresses & Events',
    previewImage: 'assets/icons/catalog/event-pastel-formal.webp',
    prompt:
        'a lavender chiffon midi dress with a pleated skirt and thin waist tie, silver heeled sandals, fresh pastel event sweetness',
  ),
  OutfitData(
    name: 'Formal Jumpsuit',
    category: 'Dresses & Events',
    previewImage: 'assets/icons/catalog/event-jumpsuit.webp',
    prompt:
        'a tailored black wide-leg jumpsuit with a plunging wrap neckline and cinched waist, metallic heels, modern dress-alternative sophistication',
  ),
  OutfitData(
    name: 'Blazer Dress',
    category: 'Dresses & Events',
    previewImage: 'assets/icons/catalog/event-blazer-dress.webp',
    prompt:
        'a sharply tailored white blazer dress with gold buttons hitting mid-thigh, clear-strap heels, power-femme cocktail statement',
  ),
];

// ---------------------------------------------------------------------------
// Vacation & Summer (12)
// ---------------------------------------------------------------------------
const List<OutfitData> _vacationSummer = [
  OutfitData(
    name: 'Linen Resort',
    category: 'Vacation & Summer',
    previewImage: 'assets/icons/catalog/vacay-linen-resort.webp',
    prompt:
        'a white linen resort outfit: an oversized white linen shirt worn open over a white cami and matching wide-leg linen pants, tan leather sandals, straw-bag energy, five-star vacation ease',
  ),
  OutfitData(
    name: 'Tropical Print',
    category: 'Vacation & Summer',
    previewImage: 'assets/icons/catalog/vacay-tropical-print.webp',
    prompt:
        'a vibrant tropical-print wrap midi dress in greens and corals, flat gold sandals, shell jewelry accents, island-dinner vibrancy',
  ),
  OutfitData(
    name: 'Flowy Maxi',
    category: 'Vacation & Summer',
    previewImage: 'assets/icons/catalog/vacay-flowy-maxi.webp',
    prompt:
        'a breezy off-white flowy maxi dress with tiered skirt and smocked bodice, leather slide sandals, sunset-walk lightness',
  ),
  OutfitData(
    name: 'Shorts & Cami',
    category: 'Vacation & Summer',
    previewImage: 'assets/icons/catalog/vacay-shorts-cami.webp',
    prompt:
        'high-waisted white denim shorts with a silky coral camisole, flat tan sandals, delicate anklet feel, easy warm-weather brightness',
  ),
  OutfitData(
    name: 'Crochet Set',
    category: 'Vacation & Summer',
    previewImage: 'assets/icons/catalog/vacay-crochet-set.webp',
    prompt:
        'a cream crochet knit set: a short-sleeve open-knit top over a matching fitted skirt, woven platform espadrilles, artisanal beach-town charm',
  ),
  OutfitData(
    name: 'Beach Cover-Up',
    category: 'Vacation & Summer',
    previewImage: 'assets/icons/catalog/vacay-cover-up.webp',
    prompt:
        'a sheer white beach cover-up kaftan with delicate embroidery over swimwear, flat leather sandals, oversized sunglasses energy, poolside elegance',
  ),
  OutfitData(
    name: 'Safari Chic',
    category: 'Vacation & Summer',
    previewImage: 'assets/icons/catalog/vacay-safari.webp',
    prompt:
        'a safari-inspired outfit: a khaki utility shirt dress with rolled sleeves and a woven belt, flat leather sandals, adventurous neutral elegance',
  ),
  OutfitData(
    name: 'Boho Vacation',
    category: 'Vacation & Summer',
    previewImage: 'assets/icons/catalog/vacay-boho.webp',
    prompt:
        'a bohemian vacation look: a paisley-print flowing midi skirt with a white off-shoulder peasant top, layered beaded necklaces, tan gladiator sandals, free-spirited wanderer style',
  ),
  OutfitData(
    name: 'Tennis Skirt Summer',
    category: 'Vacation & Summer',
    previewImage: 'assets/icons/catalog/vacay-tennis-skirt.webp',
    prompt:
        'a white pleated tennis skirt with a fitted pastel polo-style crop top, white sneakers with ankle socks, sporty summer freshness',
  ),
  OutfitData(
    name: 'Sarong Set',
    category: 'Vacation & Summer',
    previewImage: 'assets/icons/catalog/vacay-sarong.webp',
    prompt:
        'a printed silk sarong skirt tied at the hip with a fitted black one-piece-style top, flat sandals, effortless beach-to-bar transition',
  ),
  OutfitData(
    name: 'Island Evening',
    category: 'Vacation & Summer',
    previewImage: 'assets/icons/catalog/vacay-island-evening.webp',
    prompt:
        'an island evening outfit: a satin slip midi dress in sunset orange, flat metallic sandals, shell drop earrings, warm-night resort glamour',
  ),
  OutfitData(
    name: 'Sundress & Hat',
    category: 'Vacation & Summer',
    previewImage: 'assets/icons/catalog/vacay-sundress-hat.webp',
    prompt:
        'a gingham-print sundress with tie straps and a sweetheart neckline, wide-brim straw hat feel, espadrille wedges, picnic-perfect summer sweetness',
  ),
];

// ---------------------------------------------------------------------------
// Streetwear (12)
// ---------------------------------------------------------------------------
const List<OutfitData> _streetwear = [
  OutfitData(
    name: 'Oversized Fit',
    category: 'Streetwear',
    previewImage: 'assets/icons/catalog/street-oversized.webp',
    prompt:
        'an oversized streetwear fit: a boxy heavyweight graphic tee layered under an open oversized flannel shacket, baggy wide-leg jeans, chunky skate sneakers, relaxed proportions head to toe',
  ),
  OutfitData(
    name: 'Baggy Jeans & Graphic',
    category: 'Streetwear',
    previewImage: 'assets/icons/catalog/street-baggy-jeans.webp',
    prompt:
        'baggy light-wash jeans pooling over retro sneakers, a vintage-wash oversized graphic tee, a beanie feel, skate-culture ease',
  ),
  OutfitData(
    name: 'Techwear',
    category: 'Streetwear',
    previewImage: 'assets/icons/catalog/street-techwear.webp',
    prompt:
        'a black techwear outfit: a waterproof technical shell with taped seams, tapered cargo pants with straps and zip pockets, chunky black sneakers, futuristic urban utility',
  ),
  OutfitData(
    name: 'Varsity Jacket',
    category: 'Streetwear',
    previewImage: 'assets/icons/catalog/street-varsity.webp',
    prompt:
        'a classic wool varsity jacket with leather sleeves over a plain white tee, straight-leg jeans, retro basketball sneakers, collegiate street heritage',
  ),
  OutfitData(
    name: 'Puffer & Beanie',
    category: 'Streetwear',
    previewImage: 'assets/icons/catalog/street-puffer.webp',
    prompt:
        'a glossy black cropped puffer jacket with a ribbed beanie, straight-leg cargo pants, chunky sneakers, cold-weather street armor',
  ),
  OutfitData(
    name: 'Denim on Denim',
    category: 'Streetwear',
    previewImage: 'assets/icons/catalog/street-double-denim.webp',
    prompt:
        'a double-denim look: an oversized light-wash trucker jacket over a white hoodie with contrasting dark baggy jeans, fresh white sneakers, confident tonal denim play',
  ),
  OutfitData(
    name: 'Skater Fit',
    category: 'Streetwear',
    previewImage: 'assets/icons/catalog/street-skater.webp',
    prompt:
        'a skater outfit: a loose striped long-sleeve tee under a boxy graphic short-sleeve, ripped baggy jeans, classic checkered slip-on sneakers, 90s skatepark spirit',
  ),
  OutfitData(
    name: 'Windbreaker Fit',
    category: 'Streetwear',
    previewImage: 'assets/icons/catalog/street-windbreaker.webp',
    prompt:
        'a retro color-blocked windbreaker in purple and teal, black tapered joggers, chunky running sneakers, 90s athletic street revival',
  ),
  OutfitData(
    name: 'Hype Sneakerhead',
    category: 'Streetwear',
    previewImage: 'assets/icons/catalog/street-sneakerhead.webp',
    prompt:
        'a sneakerhead fit built around statement high-top sneakers in bold colors: cuffed slim joggers, a matching hoodie, a crossbody bag worn front, hype-culture coordination',
  ),
  OutfitData(
    name: 'Grunge Street',
    category: 'Streetwear',
    previewImage: 'assets/icons/catalog/street-grunge.webp',
    prompt:
        'a grunge streetwear look: an oversized band hoodie under a distressed denim vest, ripped black jeans, worn combat boots, chain accents, raw underground edge',
  ),
  OutfitData(
    name: 'Monochrome Street',
    category: 'Streetwear',
    previewImage: 'assets/icons/catalog/street-monochrome.webp',
    prompt:
        'an all-grey monochrome streetwear set: an oversized crewneck sweatshirt with matching relaxed sweatpants, triple-white sneakers, tonal minimal street style',
  ),
  OutfitData(
    name: 'Workwear Street',
    category: 'Streetwear',
    previewImage: 'assets/icons/catalog/street-workwear.webp',
    prompt:
        'a workwear-inspired street outfit: a duck-canvas chore jacket in tan, a heavyweight pocket tee, loose carpenter pants, moc-toe boots, rugged utilitarian cool',
  ),
];

// ---------------------------------------------------------------------------
// Sport & Athleisure (10)
// ---------------------------------------------------------------------------
const List<OutfitData> _sportAthleisure = [
  OutfitData(
    name: 'Matching Gym Set',
    category: 'Sport & Athleisure',
    previewImage: 'assets/icons/catalog/sport-gym-set.webp',
    prompt:
        'a matching seamless gym set in sage green: a fitted sports bra and high-waisted sculpting leggings, white training sneakers, sleek athletic confidence',
  ),
  OutfitData(
    name: 'Yoga Fit',
    category: 'Sport & Athleisure',
    previewImage: 'assets/icons/catalog/sport-yoga.webp',
    prompt:
        'a yoga outfit: soft lilac flared yoga pants with a fitted white ribbed crop tank, barefoot-friendly slip-on feel, calm studio-ready ease',
  ),
  OutfitData(
    name: 'Runner Look',
    category: 'Sport & Athleisure',
    previewImage: 'assets/icons/catalog/sport-runner.webp',
    prompt:
        'a runner outfit: lightweight black running shorts with a breathable coral technical tee, performance running shoes, a running cap feel, energetic training readiness',
  ),
  OutfitData(
    name: 'Tennis Core',
    category: 'Sport & Athleisure',
    previewImage: 'assets/icons/catalog/sport-tennis.webp',
    prompt:
        'a tennis-core outfit: a white pleated tennis dress with built-in shorts, a cream knit sweater tied over shoulders, white court sneakers, country-club sport chic',
  ),
  OutfitData(
    name: 'Golf Chic',
    category: 'Sport & Athleisure',
    previewImage: 'assets/icons/catalog/sport-golf.webp',
    prompt:
        'a golf outfit: a fitted white sleeveless polo with a navy pleated golf skirt, white golf shoes, a visor feel, crisp fairway polish',
  ),
  OutfitData(
    name: 'Track Suit',
    category: 'Sport & Athleisure',
    previewImage: 'assets/icons/catalog/sport-tracksuit.webp',
    prompt:
        'a retro track suit in navy with white side stripes: a zip-up track jacket and matching tapered track pants, classic white sneakers, sporty heritage style',
  ),
  OutfitData(
    name: 'Pilates Set',
    category: 'Sport & Athleisure',
    previewImage: 'assets/icons/catalog/sport-pilates.webp',
    prompt:
        'a pilates-princess set: a soft pink unitard-style fitted onesie with a cropped white zip hoodie, ballet-inspired sneakers, grippy-socks energy, polished studio aesthetic',
  ),
  OutfitData(
    name: 'Hiking Fit',
    category: 'Sport & Athleisure',
    previewImage: 'assets/icons/catalog/sport-hiking.webp',
    prompt:
        'a hiking outfit: stretch olive hiking leggings with a moisture-wicking tank and an open plaid overshirt, sturdy trail boots, ready-for-the-summit practicality',
  ),
  OutfitData(
    name: 'Post-Gym Athleisure',
    category: 'Sport & Athleisure',
    previewImage: 'assets/icons/catalog/sport-athleisure.webp',
    prompt:
        'an elevated athleisure look: high-waisted black leggings with an oversized cream half-zip pullover, chunky white sneakers, a smoothie-run kind of polish',
  ),
  OutfitData(
    name: 'Cycling Kit',
    category: 'Sport & Athleisure',
    previewImage: 'assets/icons/catalog/sport-cycling.webp',
    prompt:
        'a sleek cycling-inspired outfit: fitted black cycling shorts with a color-blocked performance jersey, athletic sunglasses feel, aerodynamic sporty edge',
  ),
];

// ---------------------------------------------------------------------------
// Cozy & Winter (10)
// ---------------------------------------------------------------------------
const List<OutfitData> _cozyWinter = [
  OutfitData(
    name: 'Wool Coat Classic',
    category: 'Cozy & Winter',
    previewImage: 'assets/icons/catalog/winter-wool-coat.webp',
    prompt:
        'a classic camel wool overcoat over a black turtleneck and straight-leg jeans, leather ankle boots, a wrapped scarf, timeless winter elegance',
  ),
  OutfitData(
    name: 'Puffer & Scarf',
    category: 'Cozy & Winter',
    previewImage: 'assets/icons/catalog/winter-puffer-scarf.webp',
    prompt:
        'a long quilted black puffer coat with an oversized chunky-knit scarf in cream, fleece-lined leggings, waterproof snow boots, warm practical city winter',
  ),
  OutfitData(
    name: 'Chunky Knit',
    category: 'Cozy & Winter',
    previewImage: 'assets/icons/catalog/winter-chunky-knit.webp',
    prompt:
        'an oversized chunky cable-knit sweater in oatmeal with straight-leg blue jeans, shearling-lined boots, hot-cocoa coziness with style',
  ),
  OutfitData(
    name: 'Teddy Coat',
    category: 'Cozy & Winter',
    previewImage: 'assets/icons/catalog/winter-teddy-coat.webp',
    prompt:
        'a plush cream teddy-fleece coat over a black knit dress with black tights and combat boots, soft-touch winter warmth',
  ),
  OutfitData(
    name: 'Plaid Coat',
    category: 'Cozy & Winter',
    previewImage: 'assets/icons/catalog/winter-plaid-coat.webp',
    prompt:
        'a longline plaid wool coat in grey and camel tones over a fitted black turtleneck and tailored trousers, heeled leather boots, sharp winter sophistication',
  ),
  OutfitData(
    name: 'Ski Chic',
    category: 'Cozy & Winter',
    previewImage: 'assets/icons/catalog/winter-ski-chic.webp',
    prompt:
        'an après-ski outfit: a fitted white belted ski suit with a faux-fur trimmed hood, snow boots, mirrored goggles energy, alpine resort glamour',
  ),
  OutfitData(
    name: 'Cashmere Set',
    category: 'Cozy & Winter',
    previewImage: 'assets/icons/catalog/winter-cashmere-set.webp',
    prompt:
        'a matching cashmere knit set in soft grey: a relaxed crewneck sweater with wide-leg knit pants, plush slippers-to-street loafers, luxurious loungewear polish',
  ),
  OutfitData(
    name: 'Long Coat & Boots',
    category: 'Cozy & Winter',
    previewImage: 'assets/icons/catalog/winter-long-coat.webp',
    prompt:
        'a dramatic long black wool coat sweeping past the knee over a grey knit dress, knee-high black leather boots, statement winter silhouette',
  ),
  OutfitData(
    name: 'Shearling Jacket',
    category: 'Cozy & Winter',
    previewImage: 'assets/icons/catalog/winter-shearling.webp',
    prompt:
        'a tan suede aviator jacket with cream shearling lining and collar, dark slim jeans, brown leather boots, rugged-warm winter character',
  ),
  OutfitData(
    name: 'Turtleneck Layers',
    category: 'Cozy & Winter',
    previewImage: 'assets/icons/catalog/winter-turtleneck-layers.webp',
    prompt:
        'a layered winter look: a fitted white turtleneck under a sleeveless longline knit vest in taupe, matching wide trousers, ankle boots, dimensional tonal layering',
  ),
];

// ---------------------------------------------------------------------------
// Men Casual (12)
// ---------------------------------------------------------------------------
const List<OutfitData> _menCasual = [
  OutfitData(
    name: 'White Tee & Jeans',
    category: 'Men Casual',
    previewImage: 'assets/icons/catalog/men-white-tee-jeans.webp',
    prompt:
        "a men's classic casual outfit: a well-fitted heavyweight white crew-neck tee with dark straight-leg jeans, clean white leather sneakers, a simple everyday uniform done right",
  ),
  OutfitData(
    name: 'Polo & Chinos',
    category: 'Men Casual',
    previewImage: 'assets/icons/catalog/men-polo-chinos.webp',
    prompt:
        "a men's smart casual look: a fitted navy pique polo with slim beige chinos, white minimal sneakers, a casual leather-strap watch, clean weekend polish",
  ),
  OutfitData(
    name: 'Hoodie & Joggers',
    category: 'Men Casual',
    previewImage: 'assets/icons/catalog/men-hoodie-joggers.webp',
    prompt:
        "a men's relaxed set: a heavyweight grey hoodie with tapered black joggers, chunky white sneakers, comfortable athletic ease",
  ),
  OutfitData(
    name: 'Flannel Layered',
    category: 'Men Casual',
    previewImage: 'assets/icons/catalog/men-flannel.webp',
    prompt:
        "a men's layered flannel look: an open green-and-navy plaid flannel over a white tee, slim dark jeans, tan suede boots, easygoing rugged charm",
  ),
  OutfitData(
    name: 'Denim Jacket',
    category: 'Men Casual',
    previewImage: 'assets/icons/catalog/men-denim-jacket.webp',
    prompt:
        "a men's denim jacket outfit: a medium-wash trucker jacket over a plain black tee, grey slim jeans, white sneakers, timeless casual layering",
  ),
  OutfitData(
    name: 'Henley & Jeans',
    category: 'Men Casual',
    previewImage: 'assets/icons/catalog/men-henley.webp',
    prompt:
        "a men's henley look: a fitted long-sleeve olive henley with sleeves pushed up, dark slim jeans, brown leather boots, effortless masculine simplicity",
  ),
  OutfitData(
    name: 'Linen Summer',
    category: 'Men Casual',
    previewImage: 'assets/icons/catalog/men-linen.webp',
    prompt:
        "a men's summer linen outfit: a relaxed white linen short-sleeve shirt with light beige linen trousers, leather sandals or espadrilles, breathable vacation ease",
  ),
  OutfitData(
    name: 'Bomber Jacket',
    category: 'Men Casual',
    previewImage: 'assets/icons/catalog/men-bomber.webp',
    prompt:
        "a men's bomber look: a matte black bomber jacket over a white tee, slim grey jeans, minimal black sneakers, sleek modern casual edge",
  ),
  OutfitData(
    name: 'Oversized Street',
    category: 'Men Casual',
    previewImage: 'assets/icons/catalog/men-oversized-street.webp',
    prompt:
        "a men's oversized streetwear fit: a boxy graphic tee with baggy jeans, chunky retro sneakers, a crossbody bag worn front, relaxed street proportions",
  ),
  OutfitData(
    name: 'Varsity Fit',
    category: 'Men Casual',
    previewImage: 'assets/icons/catalog/men-varsity.webp',
    prompt:
        "a men's varsity outfit: a navy wool varsity jacket with cream leather sleeves over a white tee, straight-leg jeans, retro basketball sneakers, collegiate cool",
  ),
  OutfitData(
    name: 'Overshirt Layers',
    category: 'Men Casual',
    previewImage: 'assets/icons/catalog/men-overshirt.webp',
    prompt:
        "a men's overshirt look: a heavyweight tan corduroy overshirt over a white tee, olive chinos, white sneakers, textural smart-casual layering",
  ),
  OutfitData(
    name: 'Athleisure Clean',
    category: 'Men Casual',
    previewImage: 'assets/icons/catalog/men-athleisure.webp',
    prompt:
        "a men's clean athleisure look: a fitted black performance tee with tapered tech joggers, minimal running sneakers, a sleek sporty everyday kit",
  ),
];

// ---------------------------------------------------------------------------
// Men Sharp (12)
// ---------------------------------------------------------------------------
const List<OutfitData> _menSharp = [
  OutfitData(
    name: 'Classic Navy Suit',
    category: 'Men Sharp',
    previewImage: 'assets/icons/catalog/men-navy-suit.webp',
    prompt:
        "a men's classic navy two-piece suit with a crisp white dress shirt, a subtle silk tie, brown leather oxford shoes, impeccable tailored fit",
  ),
  OutfitData(
    name: 'Black Tux',
    category: 'Men Sharp',
    previewImage: 'assets/icons/catalog/men-black-tux.webp',
    prompt:
        "a men's black tuxedo with satin peak lapels, a white pleated dress shirt with a black bow tie, patent leather shoes, black-tie formal perfection",
  ),
  OutfitData(
    name: 'Blazer & Turtleneck',
    category: 'Men Sharp',
    previewImage: 'assets/icons/catalog/men-blazer-turtleneck.webp',
    prompt:
        "a men's blazer and turtleneck combination: a charcoal wool blazer over a fitted black merino turtleneck, dark tailored trousers, Chelsea boots, refined modern sharpness",
  ),
  OutfitData(
    name: 'Business Casual',
    category: 'Men Sharp',
    previewImage: 'assets/icons/catalog/men-business-casual.webp',
    prompt:
        "a men's business casual outfit: a light-blue oxford shirt with navy chinos and a brown leather belt, suede loafers, no tie, relaxed professional competence",
  ),
  OutfitData(
    name: 'Double-Breasted',
    category: 'Men Sharp',
    previewImage: 'assets/icons/catalog/men-double-breasted.webp',
    prompt:
        "a men's double-breasted grey suit with a tonal knit tie and white shirt, polished black derby shoes, commanding classic power dressing",
  ),
  OutfitData(
    name: 'Old Money Prep',
    category: 'Men Sharp',
    previewImage: 'assets/icons/catalog/men-old-money.webp',
    prompt:
        "a men's old money look: a navy cable-knit sweater over a white collared shirt, pressed stone chinos, brown penny loafers, a heritage watch feel, quiet generational polish",
  ),
  OutfitData(
    name: 'Trench & Tailored',
    category: 'Men Sharp',
    previewImage: 'assets/icons/catalog/men-trench.webp',
    prompt:
        "a men's trench look: a classic beige trench coat over a charcoal suit with an open-collar white shirt, black leather shoes, cinematic city sophistication",
  ),
  OutfitData(
    name: 'Summer Suit',
    category: 'Men Sharp',
    previewImage: 'assets/icons/catalog/men-summer-suit.webp',
    prompt:
        "a men's light summer suit in sand-colored linen-blend with a white open-collar shirt, no tie, tan loafers without socks, breezy riviera elegance",
  ),
  OutfitData(
    name: 'Monochrome Black',
    category: 'Men Sharp',
    previewImage: 'assets/icons/catalog/men-monochrome-black.webp',
    prompt:
        "a men's all-black tailored look: a black slim suit with a black dress shirt open at the collar, black leather Chelsea boots, sleek evening confidence",
  ),
  OutfitData(
    name: 'Overcoat Formal',
    category: 'Men Sharp',
    previewImage: 'assets/icons/catalog/men-overcoat.webp',
    prompt:
        "a men's winter formal look: a long charcoal wool overcoat over a navy suit with a burgundy scarf, black leather gloves feel, polished cold-weather authority",
  ),
  OutfitData(
    name: 'Shirt & Slacks',
    category: 'Men Sharp',
    previewImage: 'assets/icons/catalog/men-shirt-slacks.webp',
    prompt:
        "a men's minimal sharp outfit: a crisp white dress shirt with sleeves rolled, tailored grey slacks, a slim black belt, polished black loafers, clean effortless refinement",
  ),
  OutfitData(
    name: 'Three-Piece',
    category: 'Men Sharp',
    previewImage: 'assets/icons/catalog/men-three-piece.webp',
    prompt:
        "a men's three-piece suit in deep charcoal with a matching waistcoat, white shirt and silk tie, a pocket-square accent, polished oxfords, maximum formal gravitas",
  ),
];
