import SwiftUI

struct DogView: View {
    @EnvironmentObject var dogVM: DogViewModel
    
    var body: some View {
        Image("MainDogImage")
            .resizable()
            .aspectRatio(contentMode: .fit)
            .onAppear {
                dogVM.refresh()
            }
    }
}

struct DogView_Previews: PreviewProvider {
    static var previews: some View {
        DogView()
            .environmentObject(DogViewModel())
    }
}
