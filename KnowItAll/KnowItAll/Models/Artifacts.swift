import Foundation

/// Collectibles Atlas hands out. Each one carries a bit of lore so collecting them teaches too.
struct Artifact: Identifiable, Hashable {
    enum Trigger: Hashable {
        case firstLesson
        case unitComplete(String)
        case chest(String)        // drawn from a fragment chest for this territory
        case combo(Int)
        case perfectLesson
        case streak(Int)
        case relight              // reviewed a faded region
    }

    let id: String
    let name: String
    let symbol: String
    let howEarned: String
    let lore: String
    let trigger: Trigger

    static let all: [Artifact] = [
        Artifact(id: "dynamo", name: "Pearl Street Dynamo", symbol: "gearshape.2.fill",
                 howEarned: "Finish your first lesson",
                 lore: "Edison nicknamed his big Pearl Street generators 'Jumbos' after a famous circus elephant.",
                 trigger: .firstLesson),
        Artifact(id: "compass", name: "Atlas's Brass Compass", symbol: "safari.fill",
                 howEarned: "Get a 5-answer combo",
                 lore: "Atlas claims it points toward whatever you don't know yet. It spins a lot.",
                 trigger: .combo(5)),
        Artifact(id: "niagara", name: "Niagara Turbine Blade", symbol: "water.waves",
                 howEarned: "Finish From Plant to Plug",
                 lore: "The Adams plant at Niagara was the first big hydro plant built to send AC power to a distant city.",
                 trigger: .unitComplete("plant-to-plug")),
        Artifact(id: "flawless", name: "Lineman's Gloves", symbol: "hand.raised.fill",
                 howEarned: "Finish a lesson with no misses",
                 lore: "Rubber insulating gloves are tested and rated by voltage class, and linemen inspect them before every use.",
                 trigger: .perfectLesson),
        Artifact(id: "spyglass", name: "Scout's Spyglass", symbol: "binoculars.fill",
                 howEarned: "Fragment chest, Grid and Utilities",
                 lore: "Heavy days let Atlas scout ahead. Every one reveals new ground on your map.",
                 trigger: .chest("grid")),
        Artifact(id: "insulator", name: "Glass Insulator", symbol: "drop.fill",
                 howEarned: "Fragment chest, Grid and Utilities",
                 lore: "Old glass pole insulators are popular collectibles. Some colors fetch serious money.",
                 trigger: .chest("grid")),
        Artifact(id: "core", name: "Transformer Core", symbol: "square.stack.3d.up.fill",
                 howEarned: "Finish Grid Hardware",
                 lore: "Transformer cores are built from thin laminated sheets of special steel to cut energy losses.",
                 trigger: .unitComplete("hardware")),
        Artifact(id: "lantern", name: "Storm Lantern", symbol: "flame.fill",
                 howEarned: "Reach a 7-day streak",
                 lore: "Utility crews from other states travel in to help after big storms under mutual assistance agreements.",
                 trigger: .streak(7)),
        Artifact(id: "ledger", name: "Rate Case Ledger", symbol: "book.closed.fill",
                 howEarned: "Finish How Utilities Make Money",
                 lore: "Some rate case filings run thousands of pages of testimony and exhibits.",
                 trigger: .unitComplete("money")),
        Artifact(id: "relight", name: "Cartographer's Ink", symbol: "paintbrush.pointed.fill",
                 howEarned: "Relight a faded region with a review",
                 lore: "Atlas redraws faded regions in fresh ink. Memory works the same way: use it to keep it.",
                 trigger: .relight),
        Artifact(id: "combo10", name: "Arc Flash Badge", symbol: "bolt.shield.fill",
                 howEarned: "Get a 10-answer combo",
                 lore: "Arc flash is one of the biggest hazards in electrical work, which is why crews wear rated protective clothing.",
                 trigger: .combo(10)),
        Artifact(id: "pumpturbine", name: "Pump-Turbine Diagram", symbol: "arrow.triangle.2.circlepath",
                 howEarned: "Fragment chest, Grid and Utilities",
                 lore: "At pumped storage stations like Bath County, the same machine runs as a pump going uphill and a turbine coming down.",
                 trigger: .chest("grid")),
        Artifact(id: "drillbit", name: "Spindletop Drill Bit", symbol: "drop.triangle.fill",
                 howEarned: "Fragment chest, Energy Markets",
                 lore: "Spindletop's 1901 gusher sprayed oil far above the derrick for days before crews brought it under control.",
                 trigger: .chest("energy")),
        Artifact(id: "lnggauge", name: "LNG Tank Gauge", symbol: "thermometer.snowflake",
                 howEarned: "Fragment chest, Energy Markets",
                 lore: "LNG is stored at about minus 260 degrees Fahrenheit, cold enough to keep methane liquid.",
                 trigger: .chest("energy")),
        Artifact(id: "valdezpipe", name: "Valdez Pipe Section", symbol: "cylinder.split.1x2.fill",
                 howEarned: "Fragment chest, Energy Markets",
                 lore: "Long stretches of the Trans-Alaska Pipeline run above ground on supports so the warm oil does not thaw the permafrost.",
                 trigger: .chest("energy")),
        Artifact(id: "claytally", name: "Clay Tally", symbol: "tablecells.fill",
                 howEarned: "Fragment chest, History",
                 lore: "Mesopotamian scribes pressed a reed stylus into wet clay. Those wedge-shaped marks gave cuneiform its name.",
                 trigger: .chest("history")),
        Artifact(id: "oxhide", name: "Uluburun Ingot", symbol: "rectangle.compress.vertical",
                 howEarned: "Fragment chest, History",
                 lore: "Many of the Uluburun copper ingots had a four-handled oxhide shape that made them easier to carry.",
                 trigger: .chest("history")),
        Artifact(id: "ostrakon", name: "Ostrakon", symbol: "square.and.pencil",
                 howEarned: "Fragment chest, History",
                 lore: "An Athenian ostracism needed a minimum number of votes before anyone could be sent away.",
                 trigger: .chest("history")),
        Artifact(id: "streak30", name: "Golden Meridian", symbol: "globe.americas.fill",
                 howEarned: "Reach a 30-day streak",
                 lore: "A meridian is a line from pole to pole. Thirty days in a row means you're circling the globe.",
                 trigger: .streak(30))
    ]
}
