import Foundation

enum S {
    static var isSv: Bool {
        let sharedValue = PantryShared.sharedDefaults?.string(forKey: "app_language")
        let standardValue = UserDefaults.standard.string(forKey: "app_language")
        return (sharedValue ?? standardValue) == "sv"
    }

    // MARK: – Tabs
    static var pantry:              String { isSv ? "Skafferi"                      : "Pantry" }
    static var statistics:          String { isSv ? "Statistik"                     : "Statistics" }
    static var shoppingList:        String { isSv ? "Inköpslista"                   : "Shopping List" }
    static var ok:                  String { isSv ? "OK"                            : "OK" }

    // MARK: – Home
    static var searchItems:         String { isSv ? "Sök varor"                     : "Search items" }
    static var edit:                String { isSv ? "Redigera"                      : "Edit" }
    static var delete:              String { isSv ? "Radera"                        : "Delete" }
    static var ateIt:               String { isSv ? "Åt upp den"                    : "Ate it" }
    static var hadToToss:           String { isSv ? "Fick slänga"                   : "Had to toss" }
    static var total:               String { isSv ? "Totalt"                        : "Total" }
    static var urgent:              String { isSv ? "Brådskande"                    : "Urgent" }
    static var fresh:               String { isSv ? "Fräscht"                       : "Fresh" }
    static var daysLeft:            String { isSv ? "Dagar kvar"                    : "Days Left" }
    static var nameSort:            String { isSv ? "Namn"                          : "Name" }
    static var category:            String { isSv ? "Kategori"                      : "Category" }
    static var aToZ:                String { isSv ? "A–Ö"                           : "A–Z" }
    static var sortOptions:         String { isSv ? "Sortera"                       : "Sort" }

    static func itemCount(_ n: Int) -> String {
        isSv ? "\(n) \(n == 1 ? "vara" : "varor")" : "\(n) \(n == 1 ? "item" : "items")"
    }
    static func expiringWithin3(_ n: Int) -> String {
        isSv
            ? "\(n) \(n == 1 ? "vara" : "varor") går ut inom 3 dagar"
            : "\(n) \(n == 1 ? "item" : "items") expiring within 3 days"
    }

    // MARK: – Shopping list actions
    static var addToShoppingList:   String { isSv ? "Lägg till i inköpslistan"      : "Add to Shopping List" }
    static var addToListQuestion:   String { isSv ? "Lägg till i inköpslistan?"     : "Add to Shopping List?" }
    static var addToListMessage:    String { isSv ? "Vill du lägga till varan i inköpslistan innan du tar bort den?" : "Add this item to your shopping list before removing it?" }
    static var addToList:           String { isSv ? "Lägg till i lista"             : "Add to List" }
    static var skip:                String { isSv ? "Hoppa över"                    : "Skip" }
    static var cancel:              String { isSv ? "Avbryt"                        : "Cancel" }
    static var howMany:             String { isSv ? "Hur många?"                    : "How many?" }
    static var add:                 String { isSv ? "Lägg till"                     : "Add" }

    // MARK: – Shopping list view
    static var clearAll:            String { isSv ? "Rensa allt"                    : "Clear All" }
    static var clearListTitle:      String { isSv ? "Rensa inköpslistan?"           : "Clear Shopping List?" }
    static var clearListMessage:    String { isSv ? "Alla varor tas bort."          : "This will remove all items." }
    static var clear:               String { isSv ? "Rensa"                         : "Clear" }
    static var checkedSection:      String { isSv ? "Avbockat"                      : "Checked" }
    static var emptyListTitle:      String { isSv ? "Inköpslistan är tom"           : "Shopping list is empty" }
    static var emptyListSub:        String { isSv ? "Lägg till varor manuellt eller håll in en vara i skafferiet för att lägga till den här." : "Add items manually or long-press an item in the pantry to add it here." }
    static var addShoppingItem:     String { isSv ? "Lägg till vara"                : "Add Item" }
    static var editShoppingItem:    String { isSv ? "Redigera vara"                 : "Edit Item" }
    static var shoppingItemName:    String { isSv ? "Vara"                          : "Item" }
    static var shoppingItemPlaceholder: String { isSv ? "Skriv en vara"             : "Enter an item" }
    static var quantityValue:       String { isSv ? "Antal: %d"                     : "Quantity: %d" }
    static var addCustomItem:       String { isSv ? "Lägg till manuellt"            : "Add Manually" }

    // MARK: – Empty / filter messages
    static var noItems:             String { isSv ? "Inga varor ännu."              : "No items yet." }
    static var noUrgent:            String { isSv ? "Inga brådskande varor just nu." : "No urgent items right now." }
    static var noFresh:             String { isSv ? "Inga fräscha varor just nu."   : "No fresh items right now." }
    static var noSearchResults:     String { isSv ? "Inga resultat"                 : "No results" }
    static var noMatchesSearch:     String { isSv ? "Inga varor matchar din sökning" : "No items match your search" }
    static var trySwitchFilter:     String { isSv ? "Testa att byta till Totalt."   : "Try switching back to Total." }
    static var emptyPantryTitle:    String { isSv ? "Ditt skafferi är tomt"          : "Your pantry is empty" }
    static var emptyPantrySub:      String { isSv ? "Scanna en vara eller lägg till manuellt" : "Scan an item or add manually" }
    static var addFirstItem:        String { isSv ? "Lägg till första varan"        : "Add First Item" }
    static var scanItem:            String { isSv ? "Scanna vara"                   : "Scan Item" }
    static var addManually:         String { isSv ? "Lägg till manuellt"            : "Add Manually" }
    static var expiryTracking:      String { isSv ? "Håll koll på bäst före-datum på ett ögonblick" : "Expiry tracking, ready in a moment" }

    // MARK: – Add / Edit Item
    static var addItem:             String { isSv ? "Ny vara"                        : "New Item" }
    static var editItem:            String { isSv ? "Redigera vara"                 : "Edit Item" }
    static var save:                String { isSv ? "Spara"                         : "Save" }
    static var done:                String { isSv ? "Klar"                          : "Done" }

    // MARK: – Cleanup
    static var cleanup:             String { isSv ? "Städa kylen"                   : "Cleanup" }
    static var cleanupKeep:         String { isSv ? "Behåll"                        : "Keep" }
    static var cleanupDiscard:      String { isSv ? "Kasta"                         : "Discard" }
    static var cleanupDoneTitle:    String { isSv ? "Klart!"                        : "All done!" }
    static var cleanupDoneSub:      String { isSv ? "Alla varor är genomgångna"     : "All items reviewed" }
    static var cleanupEmpty:        String { isSv ? "Inget att städa"               : "Nothing to clean up" }
    static var cleanupEmptySub:     String { isSv ? "Kylen verkar ren redan"        : "Your fridge looks clean already" }
    static var close:               String { isSv ? "Stäng"                         : "Close" }
    static var expiryDate:          String { isSv ? "Bäst före"                     : "Best before" }

    // Expiry question
    static var hasExpiryQuestion:   String { isSv ? "Har varan ett bäst-före-datum?" : "Does this item have an expiry date?" }
    static var hasExpiryYes:        String { isSv ? "Ja, det finns ett datum"       : "Yes, it has a date" }
    static var hasExpiryYesSub:     String { isSv ? "Förpackad vara, mejerier, kött osv." : "Packaged goods, dairy, meat, etc." }
    static var hasExpiryNo:         String { isSv ? "Nej, det är en färskvara"      : "No, it's fresh produce" }
    static var hasExpiryNoSub:      String { isSv ? "Frukt, grönsaker, bröd osv."  : "Fruit, vegetables, bread, etc." }
    static var frozenItem:          String { isSv ? "Det är en fryst vara"          : "It's a frozen item" }
    static var frozenItemSub:       String { isSv ? "Skanna bara streckkoden, ingen bäst-före-skanning." : "Scan barcode only, no expiry-date scan." }

    // Scan
    static var scanProduct:         String { isSv ? "Skanna produkt"                : "Scan Product" }
    static var scanBothHint:        String { isSv ? "Skanna streckkod, sedan bäst-före-datum" : "Scan barcode, then expiry date" }
    static var scanBothDone:        String { isSv ? "Streckkod och datum inläst"    : "Barcode and expiry date captured" }
    static var scanBarcodeOnlyHint: String { isSv ? "Skanna streckkoden för att fylla i produkten" : "Scan barcode to fill in the product" }
    static var scanBarcodeDone:     String { isSv ? "Streckkod inläst"               : "Barcode captured" }
    static var lookingUp:           String { isSv ? "Söker produkt..."              : "Looking up product…" }
    static var productNotFound:     String { isSv ? "Produkt hittades inte — fyll i manuellt" : "Product not found — fill in manually" }
    static var scannedFromPkg:      String { isSv ? "Skannat från förpackningen"    : "Scanned from product packaging" }
    static var frozenStorage:       String { isSv ? "Fryst"                          : "Frozen" }
    static var frozenStorageSub:    String { isSv ? "Den här varan sparas utan utgångsdatum." : "This item is stored without an expiry date." }
    static var scannerStepBarcode:  String { isSv ? "Streckkod"                      : "Barcode" }
    static var scannerStepExpiry:   String { isSv ? "Bäst före"                      : "Expiry" }
    static var scannerTitleBarcode: String { isSv ? "SKANNA STRECKKOD"               : "SCAN BARCODE" }
    static var scannerSubtitleBarcode: String { isSv ? "Placera streckkoden i ramen" : "Align barcode within frame" }
    static var scannerTitleExpiry:  String { isSv ? "SKANNA BÄST FÖRE"               : "SCAN EXPIRY DATE" }
    static var scannerSubtitleExpiry: String { isSv ? "Rikta kameran mot det tryckta bäst före-datumet" : "Point at the printed best before date" }
    static var scannerManualEntry:  String { isSv ? "Mata in manuellt"               : "Enter Manually" }
    static var scannerTorchOn:      String { isSv ? "Tänd ficklampan"                : "Turn flashlight on" }
    static var scannerTorchOff:     String { isSv ? "Släck ficklampan"               : "Turn flashlight off" }
    static var confirmDateTitle:    String { isSv ? "Bekräfta datum"                 : "Confirm Date" }
    static var confirmDateQuestion: String { isSv ? "Är det här bäst före-datumet?"  : "Is this the expiry date?" }
    static var adjustIfNeeded:      String { isSv ? "Justera vid behov"              : "Adjust If Needed" }
    static var expiryDateLabel:     String { isSv ? "Bäst före-datum"                : "Expiry Date" }
    static var useThisDate:         String { isSv ? "Använd detta datum"             : "Use This Date" }
    static var scanAgain:           String { isSv ? "Skanna igen"                    : "Scan Again" }
    static var scannerProcessingDate: String { isSv ? "Analyserar…"                  : "Analyzing…" }
    static var scannerDateNotFound: String { isSv ? "Inget datum hittades"           : "No date found" }

    // Fields
    static var productSection:      String { isSv ? "Produkt"                       : "Product" }
    static var namePlaceholder:     String { isSv ? "Namn"                          : "Name" }
    static var brandOptional:       String { isSv ? "Märke (valfritt)"              : "Brand (optional)" }
    static var categoryOptional:    String { isSv ? "Kategori (valfritt)"           : "Category (optional)" }
    static var bestBefore:          String { isSv ? "Bäst före"                     : "Best Before" }
    static var date:                String { isSv ? "Datum"                         : "Date" }
    static var neverExpires:        String { isSv ? "Aldrig"                        : "Never" }
    static var quantitySection:     String { isSv ? "Antal"                         : "Quantity" }
    static func quantityLabel(_ n: Int) -> String {
        isSv ? "\(n) st" : "\(n) \(n == 1 ? "item" : "items")"
    }

    // Freshness / display
    static var freshnessSection:    String { isSv ? "Hållbarhet"                    : "Freshness" }
    static var usuallyLasts:        String { isSv ? "Håller vanligtvis"             : "Usually lasts" }
    static func daysUnit(_ n: Int) -> String {
        isSv ? "\(n) dag\(n == 1 ? "" : "ar")" : "\(n) \(n == 1 ? "day" : "days")"
    }
    static var displayModeSection:  String { isSv ? "Visningsläge"                  : "Display mode" }
    static var displayModeFooter:   String { isSv ? "Styr vilken tidslinje som visas på kortet. \"Global inställning\" följer ditt val i Inställningar." : "Controls how this item's timeline appears on the card. \"Global setting\" follows your preference in Settings." }
    static var globalSetting:       String { isSv ? "Global inställning"            : "Global setting" }

    static func dateModeTitle(_ mode: DateModePreference) -> String {
        switch mode {
        case .daysSincePurchase: return isSv ? "Dagar sedan köp"         : "Days since purchase"
        case .estimatedDaysLeft: return isSv ? "Uppskattade dagar kvar"  : "Estimated days left"
        case .both:              return isSv ? "Båda"                    : "Both"
        }
    }

    // MARK: – PDaysLeftView unit labels (numeral shown separately)
    static var unitToday:    String { isSv ? "idag"         : "today" }
    static var unitDayAgo:   String { isSv ? "dag sedan"    : "day ago" }
    static var unitDaysAgo:  String { isSv ? "dagar sedan"  : "days ago" }
    static var unitDayLeft:  String { isSv ? "dag kvar"     : "day left" }
    static var unitDaysLeft: String { isSv ? "dagar kvar"   : "days left" }

    // MARK: – Recipe ingredient chip accessibility
    static var ingredientAvailable: String { isSv ? "tillgänglig" : "available" }
    static var ingredientMissing:   String { isSv ? "saknas"      : "missing" }

    // MARK: – Item Card
    static var cardToday:           String { isSv ? "Idag"                          : "Today" }
    static var cardTomorrow:        String { isSv ? "Imorgon"                       : "Tomorrow" }
    static var cardExpired:         String { isSv ? "Utgånget"                      : "Expired" }
    static var cardFrozen:          String { isSv ? "Fryst"                         : "Frozen" }
    static var cardFrozenDate:      String { isSv ? "Ingen utgång"                  : "No expiry" }
    static var cardPastEst:         String { isSv ? "Passerat est."                 : "Past est." }
    static var cardEstToday:        String { isSv ? "Est. idag"                     : "Est. today" }
    static func cardDaysAgo(_ n: Int) -> String {
        isSv ? "\(n)d sedan" : "\(n == 1 ? "1d ago" : "\(n)d ago")"
    }
    static func cardDaysLeft(_ n: Int) -> String {
        isSv ? "\(n)d kvar" : "\(n)d left"
    }
    static func cardApproxDaysLeft(_ n: Int) -> String {
        isSv ? "~\(n)d kvar" : "~\(n)d left"
    }
    static func cardAdded(_ dateStr: String) -> String {
        isSv ? "Tillagd \(dateStr)" : "Added \(dateStr)"
    }

    // MARK: – Settings
    static var settingsTitle:       String { isSv ? "Inställningar"                 : "Settings" }

    // MARK: – Greeting
    static func greeting(hour: Int) -> String {
        switch hour {
        case 5..<11:  return isSv ? "God morgon"   : "Good morning"
        case 11..<14: return isSv ? "God middag"   : "Good day"
        case 14..<18: return isSv ? "God eftermiddag" : "Good afternoon"
        case 18..<23: return isSv ? "God kväll"    : "Good evening"
        default:      return isSv ? "God natt"     : "Good night"
        }
    }

    // MARK: – Expiry timeline
    static func timelineSummary(_ n: Int) -> String {
        isSv ? "\(n) \(n == 1 ? "vara" : "varor") de närmaste två veckorna"
             : "\(n) \(n == 1 ? "item" : "items") over the next 2 weeks"
    }
    static func timelineBusiest(_ weekday: String) -> String {
        isSv ? "mest \(weekday)" : "busiest \(weekday)"
    }
    static func timelineLaterBucket(_ n: Int) -> String {
        isSv ? "Senare · \(n) \(n == 1 ? "vara" : "varor")" : "Later · \(n) \(n == 1 ? "item" : "items")"
    }
    static func timelineEmptyDay(_ day: String) -> String {
        isSv ? "\(day) · inget" : "\(day) · nothing"
    }
    static var timelineAccessibility: String {
        isSv ? "Tidslinje för bäst före-datum" : "Expiry timeline"
    }

    // MARK: – Shopping lists
    static var shoppingListDefaultName: String { isSv ? "Inköpslista"              : "Shopping list" }
    static var shoppingListsEmpty:      String { isSv ? "Listan är tom"            : "This list is empty" }
    static var shoppingListsEmptySub:   String { isSv ? "Lägg till varor nedan, eller svep en vara i skafferiet." : "Add items below, or swipe an item in your pantry." }
    static var newListTitle:            String { isSv ? "Ny lista"                 : "New list" }
    static var newListPlaceholder:      String { isSv ? "Listans namn"             : "List name" }
    static var renameListTitle:         String { isSv ? "Byt namn på listan"       : "Rename list" }
    static var setAsDefaultList:        String { isSv ? "Använd som standard"      : "Set as default" }
    static var deleteList:              String { isSv ? "Ta bort listan"           : "Delete list" }
    static var addItemRow:              String { isSv ? "Lägg till vara"           : "Add item" }
    static var uncategorised:           String { isSv ? "Övrigt"                   : "Other" }
    static func checkedCount(_ n: Int) -> String {
        isSv ? "Avklarat · \(n)" : "Checked · \(n)"
    }
    static func listProgress(_ done: Int, _ total: Int) -> String {
        isSv ? "\(done) av \(total)" : "\(done) of \(total)"
    }

    // MARK: – Swipe toast
    static func loggedAte(_ name: String) -> String {
        isSv ? "\(name) – uppäten" : "\(name) — eaten"
    }
    static func loggedTossed(_ name: String) -> String {
        isSv ? "\(name) – slängd" : "\(name) — tossed"
    }
    static func addedToList(_ list: String) -> String {
        isSv ? "Tillagd i \(list)" : "Added to \(list)"
    }
    static var undo:                    String { isSv ? "Ångra"                    : "Undo" }

    // MARK: – Bottom navigation menu
    static var navMenuCollapse:     String { isSv ? "Stäng menyn"                    : "Close menu" }
    static func navMenuExpand(_ section: String) -> String {
        isSv ? "Öppna menyn. Nuvarande vy: \(section)" : "Open menu. Current section: \(section)"
    }
    static var freshProduceDisplay: String { isSv ? "Visning för färskvaror"        : "Fresh Produce Display" }
    static var freshProduceFooter:  String { isSv ? "Styr hur tidslinjemärket visas på varukort. Kan åsidosättas per vara när du lägger till den." : "Controls how the timeline badge appears on item cards. Can be overridden per item when adding." }
    static var expiryNotifications: String { isSv ? "Utgångspåminnelser"            : "Expiry Notifications" }
    static var whenToRemindYou:     String { isSv ? "När ska vi påminna dig?"       : "When To Remind You" }
    static var reminderPicker:      String { isSv ? "Påminnelse"                    : "Reminder" }
    static var onExpiryDay:         String { isSv ? "På utgångsdagen"               : "On expiry day" }
    static var oneDayBefore:        String { isSv ? "1 dag innan"                   : "1 day before" }
    static func nDaysBefore(_ n: Int) -> String {
        isSv ? "\(n) dagar innan" : "\(n) days before"
    }
    static var timeLabel:           String { isSv ? "Tid"                           : "Time" }
    static var previewSection:      String { isSv ? "Förhandsgranskning"            : "Preview" }
    static var pantryReminder:      String { isSv ? "Skafferipåminnelse"            : "Pantry Reminder" }
    static func deliveredAt(_ s: String) -> String {
        isSv ? "Levereras kl. \(s)" : "Delivered at \(s)"
    }
    static var iCloudSync:          String { isSv ? "iCloud-synk"                   : "iCloud Sync" }
    static var iCloudSubtitle:      String { isSv ? "iCloud · CloudKit"             : "iCloud · CloudKit" }
    static var iCloudSyncFooter:    String { isSv ? "Ditt skafferi synkroniseras automatiskt mellan alla dina enheter via iCloud. Kräver att iCloud är inloggat." : "Your pantry syncs automatically across all your devices via iCloud. Requires iCloud to be signed in." }
    static var openNotifSettings:   String { isSv ? "Öppna aviseringsinställningar" : "Open iPhone Notification Settings" }
    static var cloudSynced:         String { isSv ? "Synkroniserad"                 : "Synced" }
    static var cloudSyncing:        String { isSv ? "Synkroniserar..."              : "Syncing…" }
    static var cloudSyncError:      String { isSv ? "Synkroniseringsfel"            : "Sync error" }

    static func notifFooter(_ status: String) -> String {
        switch status {
        case "authorized":
            return isSv ? "Pantry schemalägger en lokal påminnelse för varje vara baserat på bäst-före-datum." : "Pantry will schedule a local reminder for each item based on its expiry date."
        case "denied":
            return isSv ? "Aviseringar är inaktiverade på systemnivå. Aktivera dem i Inställningar för att få påminnelser." : "Notifications are disabled at the system level. Enable them in Settings to receive reminders."
        default:
            return isSv ? "Slå på detta för att få lokala påminnelser innan mat går ut." : "Turn this on to receive local reminders before food expires."
        }
    }
    static func previewTextForDays(_ n: Int) -> String {
        switch n {
        case 0:
            return isSv ? "Du får en påminnelse den dag en vara går ut." : "You'll get a reminder on the day an item expires."
        case 1:
            return isSv ? "Du får en påminnelse en dag innan en vara går ut." : "You'll get a reminder one day before an item expires."
        default:
            return isSv ? "Du får en påminnelse \(n) dagar innan en vara går ut." : "You'll get a reminder \(n) days before an item expires."
        }
    }

    // MARK: – Receipt scanning
    static var scanReceipt:           String { isSv ? "Scanna kvitto"                 : "Scan Receipt" }
    static var scanReceiptSub:        String { isSv ? "Lägg till flera varor från ett kvitto" : "Add multiple items from a receipt" }
    static var receiptFailTitle:      String { isSv ? "Kunde inte läsa kvittot"       : "Could Not Read Receipt" }
    static var receiptFailMessage:    String { isSv ? "Vi kunde inte läsa kvittot. Prova att hålla kameran rakare och se till att kvittot är välbelyst." : "We could not read the receipt. Try holding the camera straighter and make sure the receipt is well lit." }

    // MARK: – Receipt source picker
    static var receiptSourceTitle:    String { isSv ? "Hur vill du lägga till kvittot?" : "How do you want to add the receipt?" }
    static var receiptCamera:         String { isSv ? "Skanna med kameran"           : "Scan with Camera" }
    static var receiptCameraSub:      String { isSv ? "Ta ett foto av kvittot"       : "Take a photo of the receipt" }
    static var receiptKivra:          String { isSv ? "Importera från Kivra"         : "Import from Kivra" }
    static var receiptKivraSub:       String { isSv ? "Dela en PDF från Kivra till Pantry" : "Share a PDF from Kivra to Pantry" }

    // MARK: – Kivra instructions
    static var kivraTitle:            String { isSv ? "Importera från Kivra"         : "Import from Kivra" }
    static var kivraIntro:            String { isSv ? "Kvitton i Kivra delas som PDF. Så här gör du:" : "Receipts in Kivra are shared as PDFs. Here's how:" }
    static var kivraStep1:            String { isSv ? "Öppna Kivra och välj kvittot du vill lägga till." : "Open Kivra and pick the receipt you want to add." }
    static var kivraStep2:            String { isSv ? "Tryck på dela-ikonen."        : "Tap the share icon." }
    static var kivraStep3:            String { isSv ? "Välj Pantry i dellistan."     : "Choose Pantry in the share sheet." }
    static var kivraStep4:            String { isSv ? "Kvittot läses in automatiskt när du kommer tillbaka hit." : "The receipt is read automatically when you come back here." }
    static var kivraOpenButton:       String { isSv ? "Öppna Kivra"                  : "Open Kivra" }
    static var kivraNotInstalled:     String { isSv ? "Kivra verkar inte vara installerat." : "Kivra doesn't appear to be installed." }

    // MARK: – Receipt extraction
    static var receiptNoAITitle:      String { isSv ? "Ingen AI vald"                : "No AI Selected" }
    static var receiptNoAIMessage:    String { isSv ? "Kvittoläsning fungerar bäst med Apple Intelligence eller en egen API-nyckel. Du kan välja det i Inställningar. Vi gör ett enklare försök så länge." : "Receipt reading works best with Apple Intelligence or your own API key — you can pick one in Settings. We'll make a simpler attempt for now." }
    static var receiptNoItemsFound:   String { isSv ? "Inga varor hittades på kvittot." : "No items found on the receipt." }
    static var dateMissing:           String { isSv ? "Datum saknas"                  : "Date missing" }
    static func missingDatesCount(_ n: Int) -> String {
        isSv ? "\(n) \(n == 1 ? "vara" : "varor") saknar bäst-före datum" : "\(n) \(n == 1 ? "item" : "items") missing expiry date"
    }
    static var fillInNow:             String { isSv ? "Fyll i nu →"                   : "Fill in now →" }
    static var addDateTitle:          String { isSv ? "Lägg till datum"               : "Add Dates" }
    static func itemProgress(_ n: Int, _ total: Int) -> String {
        isSv ? "Vara \(n) av \(total)" : "Item \(n) of \(total)"
    }
    static var allDatesFilled:        String { isSv ? "Alla datum ifyllda!"           : "All dates filled in!" }
    static var goToPantry:            String { isSv ? "Gå till skafferi"              : "Go to Pantry" }
    static var scanExpiryDate:        String { isSv ? "Skanna datum"                  : "Scan Date" }
    static var scanExpiryDateSub:     String { isSv ? "Rikta kameran mot bäst-före-datumet" : "Point camera at the best before date" }

    // MARK: – Recipes tab

    static var recipesTab:              String { isSv ? "Recept"                                 : "Recipes" }
    static var recipeHeaderTitle:       String { isSv ? "Baserat på vad som snart går ut"        : "Based on what's expiring soon" }
    static var recipeHeaderTitleAll:    String { isSv ? "Baserat på varor i skafferiet"          : "Based on pantry items" }
    static var regenerateSuggestions:   String { isSv ? "Generera nya förslag"                   : "Generate New Suggestions" }
    static var generatingSuggestions:   String { isSv ? "Genererar förslag..."                   : "Generating suggestions…" }
    static var noSuggestionsYet:        String { isSv ? "Tryck på knappen nedan för att generera receptförslag." : "Tap the button below to generate recipe suggestions." }
    static var recipesEmptyTitle:       String { isSv ? "Inga varor att utgå från"               : "Nothing expiring soon" }
    static var recipesEmptySub:         String { isSv ? "Lägg till varor för att få receptförslag." : "Add items to get recipe suggestions." }
    static var recipesEmptyAllTitle:    String { isSv ? "Inga varor i skafferiet"                : "No pantry items yet" }
    static var recipesEmptyAllSub:      String { isSv ? "Lägg till varor för att få receptförslag från hela skafferiet." : "Add items to generate recipe suggestions from your whole pantry." }
    static var missingIngredients:      String { isSv ? "Saknade ingredienser"                   : "Missing Ingredients" }
    static var addMissingToListTitle:   String { isSv ? "Inköpslista"                              : "Shopping List" }
    static var addMissingToListSub:     String { isSv ? "Lägg till saknade ingredienser i inköpslistan" : "Add missing ingredients to your shopping list" }

    static var recipeBandRescue:        String { isSv ? "ANVÄND FÖRST"                            : "USE THESE FIRST" }
    static var recipeBandPantry:        String { isSv ? "FRÅN SKAFFERIET"                         : "FROM YOUR PANTRY" }
    static var recipeBandPrompt:        String { isSv ? "SVAR"                                    : "ANSWER" }
    static var recipeGeneratedBadge:    String { isSv ? "AI"                                      : "AI" }
    static func recipeMinutes(_ n: Int) -> String { isSv ? "\(n) min" : "\(n) min" }
    static func recipeRescues(_ n: Int) -> String {
        isSv ? "Räddar \(n) \(n == 1 ? "vara" : "varor")" : "Rescues \(n) \(n == 1 ? "item" : "items")"
    }
    static func recipeExpiresIn(_ name: String, days: Int) -> String {
        switch days {
        case ..<0: return isSv ? "\(name) har gått ut" : "\(name) has expired"
        case 0:    return isSv ? "\(name) går ut idag" : "\(name) expires today"
        case 1:    return isSv ? "\(name) går ut imorgon" : "\(name) expires tomorrow"
        default:   return isSv ? "\(name) går ut om \(days) dagar" : "\(name) expires in \(days) days"
        }
    }
    static var recipeAskPlaceholder:    String { isSv ? "Fråga efter något…"                      : "Ask for something…" }
    static var recipeSearchPlaceholder: String { isSv ? "Sök recept"                              : "Search recipes" }
    static var recipeSavedTitle:        String { isSv ? "Sparade recept"                          : "Saved recipes" }
    static var recipeSavedEmpty:        String { isSv ? "Inga sparade recept än."                 : "No saved recipes yet." }
    static var recipeRetry:             String { isSv ? "Försök igen"                             : "Try again" }
    static var recipeDismiss:           String { isSv ? "Stäng"                                   : "Dismiss" }
    static var recipeSteps:             String { isSv ? "Gör så här"                              : "Method" }
    static var recipeIngredients:       String { isSv ? "Ingredienser"                            : "Ingredients" }
    static var recipeCookedIt:          String { isSv ? "Jag lagade den här"                      : "I cooked this" }
    static var recipeSave:              String { isSv ? "Spara"                                   : "Save" }
    static var recipeSaved:             String { isSv ? "Sparat"                                  : "Saved" }
    static var recipeShare:             String { isSv ? "Dela"                                    : "Share" }
    static var recipeStepsFailed:       String { isSv ? "Kunde inte hämta instruktioner."         : "Couldn't load the method." }
    static func recipeConsumed(_ n: Int) -> String {
        isSv ? "\(n) \(n == 1 ? "vara" : "varor") bortplockade" : "\(n) \(n == 1 ? "item" : "items") used up"
    }
    static func recipeAddedToList(_ n: Int) -> String {
        isSv ? "\(n) \(n == 1 ? "vara" : "varor") tillagda i inköpslistan" : "\(n) \(n == 1 ? "item" : "items") added to the shopping list"
    }

    static func expiringItemCount(_ n: Int) -> String {
        isSv ? "\(n) \(n == 1 ? "vara" : "varor") går ut inom 7 dagar" : "\(n) \(n == 1 ? "item" : "items") expiring within 7 days"
    }

    // MARK: – AI & Recept settings

    static var aiSettingsHeader:        String { isSv ? "AI & Recept"                            : "AI & Recipes" }
    static var aiSettingsFooter:        String { isSv ? "Välj hur receptförslag ska genereras. Apple Intelligence körs lokalt på enheten. En extern API-nyckel skickar data till en molntjänst." : "Choose how recipe suggestions are generated. Apple Intelligence runs on-device. An API key sends data to a cloud service." }
    static var difficultyEasy:          String { isSv ? "Enkel"                                  : "Easy" }
    static var difficultyMedium:        String { isSv ? "Medel"                                  : "Medium" }
    static var difficultyAdvanced:      String { isSv ? "Avancerad"                              : "Advanced" }
    static var recipeFileMissing:       String { isSv ? "Receptfilen saknas i appen."            : "The recipe file is missing from the app." }
    static func recipeDecodeFailed(_ detail: String) -> String {
        isSv ? "Kunde inte läsa recept: \(detail)" : "Couldn't read recipes: \(detail)"
    }
    static var apiKeyMissingMessage:    String { isSv ? "Ingen API-nyckel har sparats."          : "No API key has been saved." }
    static var autoGenerateTitle:       String { isSv ? "Generera automatiskt"                    : "Generate automatically" }
    static var autoGenerateSub:         String { isSv ? "Nya förslag när skafferiet ändrats"      : "New suggestions when your pantry changes" }
    static var autoGenerateFooter:      String { isSv ? "Med egen API-nyckel kostar varje generering pengar. Stäng av för att bara generera när du trycker på knappen." : "With your own API key, each generation costs money. Turn this off to generate only when you tap the button." }
    static var aiTierLocalDB:           String { isSv ? "Lokal databas"                          : "Local Database" }
    static var aiTierLocalDBSub:        String { isSv ? "Inbyggda recept, fungerar offline, ingen AI" : "Built-in recipes, works offline, no AI" }
    static var aiTierApple:             String { isSv ? "Apple Intelligence"                      : "Apple Intelligence" }
    static var aiTierAppleSub:          String { isSv ? "AI på enheten via Foundation Models"    : "On-device AI via Foundation Models" }
    static var aiTierAppleUnavailable:  String { isSv ? "Apple Intelligence är inte tillgängligt på den här enheten" : "Apple Intelligence is unavailable on this device" }
    static var aiTierAPIKey:            String { isSv ? "Egen API-nyckel"                        : "Custom API Key" }
    static var aiTierAPIKeySub:         String { isSv ? "Gemini eller OpenAI, bästa resultaten"  : "Gemini or OpenAI, best results" }
    static var apiKeyPlaceholder:       String { isSv ? "Klistra in din API-nyckel"              : "Paste your API key" }
    static var apiKeySaved:             String { isSv ? "API-nyckel sparad"                      : "API key saved" }
    static var apiKeyRemove:            String { isSv ? "Ta bort nyckel"                         : "Remove Key" }
    static var apiKeyTestButton:        String { isSv ? "Testa nyckel"                           : "Test Key" }
    static var apiKeyTesting:           String { isSv ? "Testar..."                              : "Testing…" }
    static var apiKeyValid:             String { isSv ? "Nyckel fungerar"                        : "Key is valid" }
    static var apiKeyInvalid:           String { isSv ? "Ogiltig nyckel"                         : "Invalid key" }
    static var apiKeySave:              String { isSv ? "Spara nyckel"                           : "Save Key" }
    static var apiKeyUnknownType:       String { isSv ? "Okänt nyckelformat (börja med AIza... eller sk-...)" : "Unknown key format (must start with AIza... or sk-...)" }
    static var aiBadResponse:           String { isSv ? "Oväntat svar från AI-tjänsten."            : "Unexpected response from the AI service." }

    // MARK: – Statistics
    static var statCategories:          String { isSv ? "Kategorier"                        : "Categories" }
    static var statProducts:            String { isSv ? "Produkter"                         : "Products" }
    static var statWaste:               String { isSv ? "Svinn"                             : "Waste" }
    static var statLogged:              String { isSv ? "Loggade"                           : "Logged" }
    static var statConsumed:            String { isSv ? "Förbrukade"                        : "Consumed" }
    static var statDiscarded:           String { isSv ? "Slängda"                           : "Discarded" }
    static var statWasteRate:           String { isSv ? "Svinnandel"                        : "Waste rate" }
    static var statWasteByCategory:     String { isSv ? "Svinnandel per kategori"           : "Waste Rate by Category" }
    static var statByCategory:          String { isSv ? "Per kategori"                      : "By Category" }
    static var statByProduct:           String { isSv ? "Per produkt"                       : "By Product" }
    static var statEmptyTitle:          String { isSv ? "Ingen statistik ännu"              : "No statistics yet" }
    static var statEmptySub:            String { isSv ? "Börja logga varor för att se din statistik.\nSwipa höger eller vänster på varor i skafferiet." : "Start logging items to see your statistics.\nSwipe left or right on items in Pantry." }
    static func statEstDays(_ n: Int) -> String {
        isSv ? "Est. \(n) dagar – inte tillräckligt med data" : "Est. \(n) days — not enough data yet"
    }
    static func statAvgDays(_ avg: String, _ total: Int) -> String {
        isSv ? "Snitt \(avg) dagar · \(total) loggade" : "Avg. \(avg) days · \(total) logged"
    }
    static var statOther:               String { isSv ? "Övrigt"                            : "Other" }
    static var statConsumedLabel:       String { isSv ? "Ätet"                              : "Eaten" }
    static var statDiscardedLabel:      String { isSv ? "Slängt"                            : "Tossed" }

    // MARK: – Category picker & settings
    static var catPickerTitle:          String { isSv ? "Välj kategori"                     : "Choose Category" }
    static var catCustomHeader:         String { isSv ? "Anpassad"                          : "Custom" }
    static var catCustomPlaceholder:    String { isSv ? "Ange kategori…"                    : "Enter a category…" }
    static var catCustomUse:            String { isSv ? "Använd den här"                    : "Use This" }
    static var catNone:                 String { isSv ? "Ingen kategori"                    : "No category" }
    static var catSettingsTitle:        String { isSv ? "Kategorier"                        : "Categories" }
    static var catSettingsHeader:       String { isSv ? "Hantera kategorier"                : "Manage Categories" }
    static var catSettingsFooter:       String { isSv ? "Ordna om eller dölj kategorier. Dolda kategorier visas inte i väljaren." : "Reorder or hide categories. Hidden ones won't appear in the picker." }
    static var catAddCustom:            String { isSv ? "Lägg till anpassad kategori"       : "Add Custom Category" }
    static var catDeleteWarning:        String { isSv ? "Radera kategori?"                  : "Delete category?" }
    static var catDeleteMessage:        String { isSv ? "Varor med den här kategorin påverkas inte." : "Items with this category are not affected." }

    // MARK: – Receipt scanning (extra)
    static var readingReceipt:          String { isSv ? "Läser kvittot..."                  : "Reading receipt…" }
    static func addNItems(_ n: Int) -> String {
        isSv ? "Lägg till \(n) \(n == 1 ? "vara" : "varor")" : "Add \(n) \(n == 1 ? "item" : "items")"
    }

    // MARK: – Shopping list (extra)
    static var emptyListShort:          String { isSv ? "Listan är tom"                     : "List is empty" }
    static var clearChecked:            String { isSv ? "Rensa klara"                       : "Clear Checked" }

    // MARK: – Date shortcut chips
    static func daysChip(_ n: Int) -> String {
        isSv ? "+\(n) dagar" : "+\(n) days"
    }

    // MARK: – Freeze system
    static var freezeItem:          String { isSv ? "Frys den här varan"        : "Freeze this item" }
    static var reFreeze:            String { isSv ? "Frys igen"                 : "Re-freeze" }
    static var moveToFridge:        String { isSv ? "Flytta till kylskåp"       : "Move to fridge" }
    static var restoreOriginalDate: String { isSv ? "Återställ ursprungsdatum"  : "Restore original date" }
    static var useWithinDays:       String { isSv ? "Använd inom hur många dagar?" : "Use within how many days?" }
    static var cardDefrosted:       String { isSv ? "Tinat"                     : "Defrosted" }
    static var frozenSince:         String { isSv ? "Fryst sedan"               : "Frozen since" }
    static var originalDate:        String { isSv ? "Ursprungsdatum"            : "Original date" }
    static var putInFreezer:        String { isSv ? "Lägg i frysen"             : "Put in freezer" }
    static var putInFreezerSub:     String { isSv ? "Pausar nedräkningen"       : "Pauses the countdown" }

    // MARK: – Date scanner (redesigned)
    static var dateFoundLabel:  String { isSv ? "Datum hittat"                  : "Date found" }
    static var adjustBelow:     String { isSv ? "Justera nedan om det är fel"   : "Adjust below if wrong" }
    static var noDateYet:       String { isSv ? "Inget datum — fortsätt skanna" : "No date found — keep scanning" }
    static var enterManually:   String { isSv ? "Ange datum manuellt"           : "Enter date manually" }
    static var scanAgainShort:  String { isSv ? "↺ Skanna igen"                 : "↺ Scan again" }

    // MARK: – Widget
    static var widgetDisplayName:       String { isSv ? "Pantry"                        : "Pantry" }
    static var widgetDescription:       String { isSv ? "Håll koll på vad som behöver ätas först." : "Keep track of what should be eaten first." }
    static var widgetAllGood:           String { isSv ? "Allt ser bra ut"               : "Everything looks good" }
    static var widgetEatSoon:           String { isSv ? "Ät snart"                      : "Eat soon" }
    static var widgetSoonToEat:         String { isSv ? "Snart att äta"                 : "Eat soon" }
    static var widgetCalm:              String { isSv ? "Lugnt"                         : "Calm" }
    static var widgetStable:            String { isSv ? "Stabilt"                       : "Stable" }
    static var widgetPrioritize:        String { isSv ? "Prioritera"                    : "Prioritize" }
    static var widgetEmptyTitle:        String { isSv ? "Tomt just nu"                  : "Empty right now" }
    static var widgetEmptySubtitle:     String { isSv ? "Lägg till varor i appen för att fylla widgeten." : "Add items in the app to fill the widget." }
    static var widgetMediumEmptySubtitle: String { isSv ? "Inget behöver ätas direkt just nu." : "Nothing needs to be eaten right away." }
    static var widgetLargeSubtitleCalm: String { isSv ? "Lugnt läge i skafferiet"       : "Things are calm in the pantry" }
    static var widgetEatFirst:          String { isSv ? "Ät först"                      : "Eat first" }
    static var widgetUrgentLabel:       String { isSv ? "kritiska"                      : "urgent" }
    static var widgetFreshLabel:        String { isSv ? "fräscha"                       : "fresh" }
    static var widgetTotalLabel:        String { isSv ? "totalt"                        : "total" }
    static var widgetPlaceholderBerries: String { isSv ? "Bär"                          : "Berries" }
    static var widgetPlaceholderLeafyGreens: String { isSv ? "Bladgrönt"                : "Leafy greens" }
    static var widgetPlaceholderDairyMilk: String { isSv ? "Mejeri – mjölk"             : "Dairy – milk" }
    static var widgetPlaceholderBread:  String { isSv ? "Bröd"                          : "Bread" }

    static func widgetNeedsAttention(_ count: Int) -> String {
        isSv ? "\(count) varor behöver uppmärksamhet" : "\(count) items need attention"
    }

    static func widgetCriticalCount(_ count: Int) -> String {
        isSv ? "\(count) kritiska" : "\(count) urgent"
    }

    static func widgetHealthySummary(_ healthyCount: Int, _ totalCount: Int) -> String {
        isSv ? "\(healthyCount) av \(totalCount) varor mår bra" : "\(healthyCount) of \(totalCount) items are doing well"
    }

    static func widgetRemainingDays(_ value: Int) -> String {
        switch value {
        case ..<0:
            return isSv ? "\(abs(value)) d sedan" : "\(abs(value)) d ago"
        case 0:
            return isSv ? "Idag" : "Today"
        case 1:
            return isSv ? "1 d kvar" : "1 d left"
        default:
            return isSv ? "\(value) d kvar" : "\(value) d left"
        }
    }

    static func widgetDaysSincePurchase(_ value: Int) -> String {
        switch value {
        case 0:
            return isSv ? "Idag köpt" : "Bought today"
        case 1:
            return isSv ? "1 d sedan" : "1 d ago"
        default:
            return isSv ? "\(value) d sedan" : "\(value) d ago"
        }
    }

    // Compact freshness label used in widget rows (matches design system freshnessLabel)
    static func widgetFreshnessLabel(_ days: Int) -> String {
        if days < 0 { return isSv ? "\(abs(days))d sen" : "\(abs(days))d ago" }
        if days == 0 { return isSv ? "idag" : "today" }
        if days == 1 { return isSv ? "imorgon" : "tmrw" }
        return "\(days)d"
    }

    static var widgetNextUp:           String { isSv ? "Härnäst"                    : "Next up" }
    static var widgetExpiringEyebrow:  String { isSv ? "Utgår"                      : "Expiring" }
    static var widgetThisWeek:         String { isSv ? "den här veckan"             : "this week" }
    static var widgetExpiringHeader:   String { isSv ? "Pantry · utgår snart"       : "Pantry · expiring soon" }
    static var widgetItemsLabel:       String { isSv ? "varor"                      : "items" }
    static var widgetExpiringWord:     String { isSv ? "utgår"                      : "expiring" }
    static var widgetCountDisplayName: String { isSv ? "Pantry – Räknare"           : "Pantry Count" }
    static var widgetCountDescription: String { isSv ? "Se hur många varor går ut den här veckan." : "See how many items expire this week." }

    // MARK: – Receipt triage flow

    static var triageTitle:           String { isSv ? "Lägg till datum"              : "Add Dates" }
    static var triageAbortTitle:      String { isSv ? "Avbryt genomgång?"            : "Cancel Review?" }
    static var triageAbortMessage:    String { isSv ? "Du kan fortsätta senare från skafferiet." : "You can continue later from the pantry." }
    static var triageAbortConfirm:    String { isSv ? "Avbryt genomgång"             : "Cancel Review" }
    static var triageCameraHint:      String { isSv ? "Rikta kameran mot bäst-före datumet" : "Point camera at the best before date" }
    static var triageDateChipQuestion: String { isSv ? "Stämmer det?"               : "Is this correct?" }
    static var triageConfirmDate:     String { isSv ? "Bekräfta"                     : "Confirm" }

    static var triageFrozenTitle:     String { isSv ? "Fryst vara"                   : "Frozen Item" }
    static var triageFrozenSub:       String { isSv ? "Frysta varor får inget utgångsdatum" : "Frozen items don't get an expiry date" }

    static var triageProduceTitle:    String { isSv ? "Frukt & grönt"                : "Fresh Produce" }
    static var triageProduceSub:      String { isSv ? "Ange hur länge du tror den håller" : "Estimate how long it will last" }
    static var triageProduceNote:     String { isSv ? "Inköpsdatum sparas — vi visar hur länge den legat" : "Purchase date is saved — we show how long it's been stored" }
    static var triageSave:            String { isSv ? "Spara"                         : "Save" }

    static var triageShelfLife3:      String { isSv ? "3 dagar"                      : "3 days" }
    static var triageShelfLife5:      String { isSv ? "5 dagar"                      : "5 days" }
    static var triageShelfLife7:      String { isSv ? "1 vecka"                      : "1 week" }
    static var triageShelfLife14:     String { isSv ? "2 veckor"                     : "2 weeks" }
    static var triageShelfLifeCustom: String { isSv ? "Anpassa"                      : "Custom" }

    static var triageSkipTitle:       String { isSv ? "Hoppa över"                   : "Skip" }
    static var triageSkipSub:         String { isSv ? "Varan läggs inte till i skafferiet" : "Item won't be added to the pantry" }
    static var triageManualDate:      String { isSv ? "Ange datum manuellt"           : "Enter date manually" }

    static var triageCompletionTitle: String { isSv ? "Klart!"                       : "Done!" }
    static var triageGoToPantry:      String { isSv ? "Gå till skafferiet"           : "Go to Pantry" }

    static func triageProgress(_ current: Int, _ total: Int) -> String {
        isSv ? "Vara \(current) av \(total)" : "Item \(current) of \(total)"
    }
    static func triageCompletionSaved(_ n: Int) -> String {
        isSv ? "\(n) \(n == 1 ? "vara" : "varor") lades till i skafferiet" : "\(n) \(n == 1 ? "item" : "items") added to pantry"
    }
    static func triageCompletionSkipped(_ n: Int) -> String {
        isSv ? "\(n) \(n == 1 ? "vara" : "varor") hoppades över" : "\(n) \(n == 1 ? "item" : "items") skipped"
    }
    static func triageBannerText(_ n: Int) -> String {
        isSv ? "\(n) \(n == 1 ? "vara" : "varor") från kvitto saknar datum" : "\(n) receipt \(n == 1 ? "item" : "items") need\(n == 1 ? "s" : "") dates"
    }
    static var triageBannerContinue:  String { isSv ? "Fortsätt →"                  : "Continue →" }

    // MARK: – Item card extras

    static func daysSincePurchase(_ n: Int) -> String {
        isSv ? "Köpt för \(n) dagar sedan" : "Bought \(n) \(n == 1 ? "day" : "days") ago"
    }

    // MARK: – Household sharing

    static var householdHeader:        String { isSv ? "Hushåll"                                        : "Household" }
    static var householdSubtitle:      String { isSv ? "Dela skafferiet med hushållsmedlemmar"          : "Share your pantry with household members" }
    static var householdOwnerRole:     String { isSv ? "Ägare"                                          : "Owner" }
    static var householdMemberRole:    String { isSv ? "Medlem"                                         : "Member" }
    static var householdCreate:        String { isSv ? "Skapa hushåll"                                  : "Create Household" }
    static var householdInvite:        String { isSv ? "Bjud in"                                        : "Invite" }
    static var householdLeave:         String { isSv ? "Lämna hushåll"                                  : "Leave Household" }
    static var householdDissolve:      String { isSv ? "Upplös hushåll"                                 : "Dissolve Household" }
    static var householdFooter:        String { isSv ? "Hushållsmedlemmar delar samma skafferi i realtid via iCloud." : "Household members share the same pantry in real time via iCloud." }
    static var householdCreating:      String { isSv ? "Skapar hushåll..."                              : "Creating household…" }
    static var householdLeaveTitle:    String { isSv ? "Lämna hushåll?"                                 : "Leave Household?" }
    static var householdLeaveMsg:      String { isSv ? "Du tappar åtkomst till det delade skafferiet."  : "You will lose access to the shared pantry." }
    static var householdDissolveTitle: String { isSv ? "Upplös hushåll?"                                : "Dissolve Household?" }
    static var householdDissolveMsg:   String { isSv ? "Alla medlemmar tappar åtkomst till det delade skafferiet." : "All members will lose access to the shared pantry." }

    // MARK: – iCloud sync actions

    static var syncNow:                String { isSv ? "Synkronisera nu"                                : "Sync Now" }
    static var syncNowSub:             String { isSv ? "Skicka lokala ändringar till iCloud"            : "Push local changes to iCloud" }

    // MARK: – Share extension

    static var importingReceipt:      String { isSv ? "Importerar kvitto..."          : "Importing receipt…" }
}
