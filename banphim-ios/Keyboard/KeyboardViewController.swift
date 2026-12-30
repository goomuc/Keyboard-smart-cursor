import UIKit

final class KeyView: UIView {
    let id: String
    let label = UILabel()
    let hint = UILabel()
    let icon = UIImageView()
    var alt: String?
    init(id: String) {
        self.id = id
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        layer.cornerRadius = 5
        layer.shadowOpacity = 0.5
        layer.shadowRadius = 0
        layer.shadowOffset = CGSize(width: 0, height: 1)
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        hint.font = .systemFont(ofSize: 10)
        hint.textAlignment = .right
        icon.contentMode = .center
        [label, hint, icon].forEach(addSubview)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds
        icon.frame = bounds
        hint.frame = CGRect(x: 0, y: 1, width: bounds.width - 3, height: 12)
    }
}

final class KeyboardViewController: UIInputViewController {
    private var keys: [[KeyView]] = []
    private var layerName = "abc"
    private var shift = false
    private var vietnamese = true
    private var showHints = true
    private var shortcuts: [String: String] = [:]

    private let bar = UIStackView()
    private let preview = UILabel()
    private var picked = ""
    private var removed: [String] = []

    private enum Mode { case tap, track, erase, select, hints, done }
    private var touch: UITouch?
    private var mode = Mode.done
    private var key: KeyView?
    private var start = CGPoint.zero
    private var last = CGPoint.zero
    private var steps = 0
    private var holdTimer: Timer?

    private var before: String { textDocumentProxy.documentContextBeforeInput ?? "" }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.42, green: 0.45, blue: 0.51, alpha: 1)
        view.isMultipleTouchEnabled = true
        let height = view.heightAnchor.constraint(equalToConstant: 260)
        height.priority = UILayoutPriority(999)
        height.isActive = true
        setupBar()
        rebuild()
        requestSupplementaryLexicon { lexicon in
            DispatchQueue.main.async {
                for e in lexicon.entries where e.userInput != e.documentText {
                    self.shortcuts[e.userInput.lowercased()] = e.documentText
                }
            }
        }
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        autoShift()
    }

    private func autoShift() {
        let t = before
        let want = t.isEmpty || t.hasSuffix("\n") || t.hasSuffix(". ") || t.hasSuffix("? ") || t.hasSuffix("! ")
        if want != shift && layerName == "abc" && mode == .done { shift = want; rebuild() }
    }

    // MARK: Giao diện

    private func setupBar() {
        bar.axis = .horizontal
        bar.spacing = 6
        bar.backgroundColor = .darkGray
        bar.isHidden = true
        preview.textColor = .white
        preview.lineBreakMode = .byTruncatingHead
        preview.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        bar.addArrangedSubview(preview)
        let actions: [(String, Selector)] = [("Cut", #selector(cutText)), ("Copy", #selector(copyText)),
                                             ("Paste", #selector(pasteText)), ("✕", #selector(closeBar))]
        for (title, action) in actions {
            let button = UIButton(type: .system)
            button.setTitle(title, for: .normal)
            button.setTitleColor(.white, for: .normal)
            button.addTarget(self, action: action, for: .touchUpInside)
            bar.addArrangedSubview(button)
        }
        view.addSubview(bar)
    }

    private func rows() -> [[String]] {
        let top: [String], mid: [String], low: [String]
        switch layerName {
        case "num":
            top = "1234567890".map(String.init); mid = "-/:;()$&@\"".map(String.init); low = ["sym"] + ".,?!'".map(String.init)
        case "sym":
            top = "[]{}#%^*+=".map(String.init); mid = "_\\|~<>€£¥•".map(String.init); low = ["num"] + ".,?!'".map(String.init)
        default:
            top = "qwertyuiop".map(String.init); mid = "asdfghjkl".map(String.init); low = ["shift"] + "zxcvbnm".map(String.init)
        }
        var bottom = [layerName == "abc" ? "num" : "abc"]
        if needsInputModeSwitchKey { bottom.append("globe") }
        bottom += ["lang", "space", "return"]
        return [top, mid, low + ["del"], bottom]
    }

    private func rebuild() {
        keys.flatMap { $0 }.forEach { $0.removeFromSuperview() }
        let alts = ["1234567890", "-/;@&\"'#%", "():?!,."].map { $0.map(String.init) }
        keys = rows().enumerated().map { r, row in
            var letter = 0
            return row.map { id in
                let k = KeyView(id: id)
                if layerName == "abc" && r < 3 && id.count == 1 {
                    k.alt = alts[r][letter]
                    letter += 1
                }
                style(k, row: r)
                view.addSubview(k)
                return k
            }
        }
        view.bringSubviewToFront(bar)
        view.setNeedsLayout()
    }

    private func style(_ k: KeyView, row: Int) {
        let special = ["shift", "del", "num", "abc", "sym", "globe", "lang", "return"].contains(k.id)
        let lit = k.id == "shift" && shift
        k.backgroundColor = special && !lit ? UIColor(red: 0.47, green: 0.51, blue: 0.57, alpha: 1) : .white
        let color: UIColor = special && !lit ? .white : .black
        k.label.textColor = color
        k.hint.textColor = .gray
        k.icon.tintColor = color
        k.label.font = .systemFont(ofSize: special || k.id == "space" ? 16 : 23)
        let icons = ["shift": shift ? "shift.fill" : "shift", "del": "delete.left", "globe": "globe"]
        if let name = icons[k.id] {
            k.icon.image = UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold))
            return
        }
        let titles = ["num": ".?123", "abc": "ABC", "sym": "#+=", "lang": vietnamese ? "VI" : "EN",
                      "space": vietnamese ? "dấu cách" : "space", "return": "return"]
        k.label.text = titles[k.id] ?? (shift && layerName == "abc" ? k.id.uppercased() : k.id)
        k.hint.text = showHints || row == 0 ? k.alt : nil
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let width = view.bounds.width, gap: CGFloat = 6
        let rowHeight = view.bounds.height / 4
        let unit = (width - gap * 10) / 10
        let weights: [String: CGFloat] = ["shift": 1.3, "del": 1.3, "num": 1.4, "abc": 1.4, "sym": 1.4,
                                          "globe": 1.1, "lang": 1.2, "space": 4.5, "return": 2.2]
        for (r, row) in keys.enumerated() {
            var widths = row.map { unit * (weights[$0.id] ?? 1) }
            let total = widths.reduce(0, +)
            let room = width - gap * CGFloat(row.count + 1)
            if total > room || r == 3 { widths = widths.map { $0 * room / total } }
            var x = (width - widths.reduce(0, +) - gap * CGFloat(row.count - 1)) / 2
            for (k, w) in zip(row, widths) {
                k.frame = CGRect(x: x, y: CGFloat(r) * rowHeight + 5, width: w, height: rowHeight - 10)
                x += w + gap
            }
        }
        bar.frame = CGRect(x: 0, y: 0, width: width, height: rowHeight)
    }

    // MARK: Cảm ứng

    private func keyAt(_ p: CGPoint) -> KeyView? {
        keys.flatMap { $0 }.first { $0.frame.insetBy(dx: -3, dy: -5).contains(p) }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first else { return }
        if touch != nil {
            // Gõ nhanh hai ngón: chốt phím trước
            guard mode == .tap, let k = key, k.id != "del" else { return }
            finish()
        }
        let p = t.location(in: view)
        touch = t; start = p; last = p; steps = 0; mode = .tap; key = keyAt(p)
        key?.alpha = 0.6
        if key?.id == "del" {
            holdTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
                guard let self = self else { return }
                self.mode = .done
                self.holdTimer = Timer.scheduledTimer(withTimeInterval: 0.09, repeats: true) { [weak self] _ in
                    self?.textDocumentProxy.deleteBackward()
                }
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touch, touches.contains(t) else { return }
        let p = t.location(in: view)
        let dx = p.x - start.x, dy = p.y - start.y
        if key?.id == "del" {
            if mode == .tap && abs(dx) > 14 { holdTimer?.invalidate(); mode = .erase }
            if mode == .erase { erase(to: Int(-dx / 14)) }
            return
        }
        if key?.id == "shift" {
            if mode == .tap && abs(dy) > 20 && abs(dy) > abs(dx) {
                mode = .hints; showHints = dy < 0
            }
            if mode == .tap && dx > 14 { mode = .select }
            if mode == .select { pick(words: max(0, Int(dx / 30))) }
            return
        }
        if mode == .tap {
            // Vuốt lên trên phím có kí tự phụ
            if key?.alt != nil && (dy <= 0 ? abs(dx) < max(20, -dy) : hypot(dx, dy) <= 12) { return }
            if hypot(dx, dy) > 12 { mode = .track; last = p }
        }
        if mode == .track {
            let h = Int((p.x - last.x) / 10), v = Int((p.y - last.y) / 24)
            if h != 0 { textDocumentProxy.adjustTextPosition(byCharacterOffset: h); last.x += CGFloat(h) * 10 }
            if v != 0 { moveLine(v > 0 ? 1 : -1); last.y += CGFloat(v) * 24 }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touch, touches.contains(t) else { return }
        finish(at: t.location(in: view))
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touch, touches.contains(t) else { return }
        mode = .done
        finish()
    }

    private func finish(at p: CGPoint? = nil) {
        holdTimer?.invalidate()
        key?.alpha = 1
        let ended = mode, k = key
        touch = nil; key = nil; mode = .done
        if ended == .hints { rebuild() }
        guard ended == .tap, let pressed = k else { return }
        if let alt = pressed.alt, let p = p, p.y - start.y < -10, abs(p.x - start.x) < start.y - p.y {
            type(alt)
        } else {
            press(pressed.id)
        }
    }

    // MARK: Gõ

    private func press(_ id: String) {
        switch id {
        case "shift": shift.toggle(); rebuild()
        case "abc", "num", "sym": layerName = id; rebuild()
        case "lang": vietnamese.toggle(); rebuild()
        case "globe": advanceToNextInputMode()
        case "del": textDocumentProxy.deleteBackward(); removed = []
        case "space": type(" ")
        case "return": type("\n")
        default: type(shift && layerName == "abc" ? id.uppercased() : id)
        }
    }

    private func replace(_ old: String, with new: String) {
        for _ in 0..<old.count { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(new)
    }

    private func type(_ s: String) {
        removed = []
        closeBar()
        if [" ", "\n", ".", ",", "?", "!", ":"].contains(s) {
            let word = String(before.reversed().prefix { !$0.isWhitespace }.reversed())
            if var full = shortcuts[word.lowercased()] {
                if word.first?.isUppercase == true { full = full.prefix(1).uppercased() + full.dropFirst() }
                replace(word, with: full)
            }
        }
        let isLetter = s.count == 1 && s.first!.isASCII && s.first!.isLetter
        let word = String(before.reversed().prefix { $0.isLetter }.reversed())
        if vietnamese && isLetter && !word.isEmpty, let new = Telex.apply(word, s) {
            replace(word, with: new)
        } else {
            textDocumentProxy.insertText(s)
        }
        if shift && s != " " { shift = false; rebuild() }
        autoShift()
    }

    private func erase(to target: Int) {
        while steps < target {
            guard let c = before.last else { break }
            removed.append(String(c))
            textDocumentProxy.deleteBackward()
            steps += 1
        }
        while steps > target {
            if let c = removed.popLast() { textDocumentProxy.insertText(c) }
            steps -= 1
        }
    }

    private func moveLine(_ direction: Int) {
        // iOS không cho biết chỗ ngắt dòng, nên đây là ước lượng
        let lines = before.components(separatedBy: "\n")
        let column = lines.last?.count ?? 0
        var offset = direction * 36
        if direction < 0 && lines.count > 1 {
            let previous = lines[lines.count - 2].count
            offset = -(column + 1 + max(previous - column, 0))
        } else if direction > 0 {
            let after = (textDocumentProxy.documentContextAfterInput ?? "").components(separatedBy: "\n")
            if after.count > 1 { offset = after[0].count + 1 + min(column, after[1].count) }
        }
        textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
    }

    // MARK: Chọn chữ, cut, copy, paste

    private func pick(words: Int) {
        var rest = before[...]
        var count = 0
        while count < words && !rest.isEmpty {
            while rest.last?.isWhitespace == true { rest = rest.dropLast() }
            while let c = rest.last, !c.isWhitespace { rest = rest.dropLast() }
            count += 1
        }
        picked = String(before.dropFirst(rest.count))
        preview.text = "  " + (hasFullAccess ? picked : "Bật Truy cập đầy đủ để Copy/Paste")
        bar.isHidden = false
    }

    @objc private func cutText() {
        guard hasFullAccess, !picked.isEmpty else { return }
        UIPasteboard.general.string = picked
        if before.hasSuffix(picked) { replace(picked, with: "") }
        picked = ""
        preview.text = "  Đã cắt"
    }

    @objc private func copyText() {
        guard hasFullAccess, !picked.isEmpty else { return }
        UIPasteboard.general.string = picked
        preview.text = "  Đã sao chép"
    }

    @objc private func pasteText() {
        guard hasFullAccess, let s = UIPasteboard.general.string else { return }
        textDocumentProxy.insertText(s)
        closeBar()
    }

    @objc private func closeBar() {
        bar.isHidden = true
        picked = ""
    }
}
