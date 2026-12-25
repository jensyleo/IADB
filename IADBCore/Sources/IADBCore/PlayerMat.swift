import Foundation

/// The places printed on a player mat, and which of them each card goes to.
public enum MatSlot: String, CaseIterable, Sendable {
    case heroClass, weapon, modification, equipment, armor, supply, reward

    /// How many places the mat has for it.
    public var places: Int {
        switch self {
        case .heroClass: 6
        case .weapon, .modification, .reward: 2
        case .equipment: 3
        case .armor, .supply: 1
        }
    }

    private static let weapons: Set<String> = ["Blaster", "Blade", "Lightsaber", "Staff", "Fist"]

    /// Nil for what has no place on the mat, such as a second hero sheet or a mission card.
    public static func of(_ category: CardCategory, traits: [String], attacks: Bool) -> MatSlot? {
        switch category {
        // A hero's starting weapon is a card of their class, and lies where weapons go.
        case .heroClass: weapons.isDisjoint(with: traits) || traits.contains("Modification") ? .heroClass : .weapon
        case .reward: .reward
        case .item, .equipment, .weapon:
            if traits.contains("Modification") { .modification }
            else if traits.contains("Armor") { .armor }
            else if category == .weapon || attacks || !weapons.isDisjoint(with: traits) { .weapon }
            // Supply cards are the ones used up.
            else if traits.contains("Consumable") || traits.contains("Valuable") { .supply }
            else { .equipment }
        default: nil
        }
    }
}
