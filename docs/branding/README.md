# PaisaPilot mark

The two ledger lines echo the bars of ₹. Their angled ends follow the edge of a northeast compass needle.

Edit [paisapilot.svg](paisapilot.svg) on its 96-unit square. The Quiet Ledger palette comes from [theme.dart](../../app/lib/ui/theme.dart). Teal `#086052` forms the field and needle cutout, mint `#DCF1E7` the lines and needle, and seafoam `#86D8C6` the trailing facet.

Render each PNG directly from the SVG. Scale the paths around (48, 48), keeping the field full size.

| Destination | Path scale | Corners |
| --- | ---: | --- |
| README mark (192 px) and web favicon (32 px) | 100% | 20-unit radius |
| Android mipmaps (48, 72, 96, 144, 192 px) | 91% | 20-unit radius |
| iOS AppIcon catalog and regular web icons | 91% | Opaque square |
| Maskable web icons | 80% | Opaque square |

Inside the app, [brand.dart](../../app/lib/ui/brand.dart) draws the same paths in code, at 100% with the 20-unit radius. Update it when the SVG changes.

Use the sizes in the iOS asset catalog and web manifest. Keep the teal field behind the artwork on both light and dark pages.
