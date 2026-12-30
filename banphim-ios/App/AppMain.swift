import SwiftUI

@main
struct VNKeyboardApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

struct ContentView: View {
    @State private var text = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Bật bàn phím").font(.title2.bold())
            Text("Cài đặt → Cài đặt chung → Bàn phím → Bàn phím → Thêm bàn phím mới → Việt cổ điển.")
            Text("Muốn Copy/Paste: chọn bàn phím vừa thêm rồi bật Cho phép truy cập đầy đủ.")
            Text("Phím tắt: Cài đặt → Cài đặt chung → Bàn phím → Thay thế văn bản.")
            Text("Gõ thử:").bold()
            TextEditor(text: $text).border(Color.gray)
        }
        .padding()
    }
}
