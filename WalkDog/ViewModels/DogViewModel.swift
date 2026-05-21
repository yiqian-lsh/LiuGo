import Foundation
import Combine

// MARK: - Dog ViewModel
class DogViewModel: ObservableObject {
    @Published var dog: Dog = .default
    
    private let storage = StorageService.shared
    private var cancellables = Set<AnyCancellable>()
    
    init() {
        dog = storage.dog
        
        // 监听 storage.dog 的变化
        storage.$dog
            .receive(on: DispatchQueue.main)
            .sink { [weak self] newDog in
                self?.dog = newDog
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Get Equipped Outfits
    
    func getEquippedOutfits() -> [String] {
        return Array(storage.equippedItems)
    }
    
    // MARK: - Refresh
    
    func refresh() {
        dog = storage.dog
    }
    
    // MARK: - Toggle Fostering
    
    func toggleFostering() {
        dog.isFostering.toggle()
        storage.dog.isFostering = dog.isFostering
        storage.saveData()
    }
}
