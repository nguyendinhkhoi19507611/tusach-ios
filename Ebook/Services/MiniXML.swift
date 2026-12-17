import Foundation

/// Cây XML đơn giản (chỉ dùng để đọc container.xml và tệp OPF của EPUB).
final class MiniXMLNode {
    let name: String
    let attributes: [String: String]
    var children: [MiniXMLNode] = []
    var text = ""

    init(name: String, attributes: [String: String]) {
        self.name = name
        self.attributes = attributes
    }

    /// Phần tử con (ở mọi cấp) đầu tiên có tên `name`.
    func first(_ name: String) -> MiniXMLNode? {
        for child in children {
            if child.name == name { return child }
            if let found = child.first(name) { return found }
        }
        return nil
    }

    /// Tất cả phần tử con (ở mọi cấp) có tên `name`.
    func all(_ name: String) -> [MiniXMLNode] {
        var result: [MiniXMLNode] = []
        for child in children {
            if child.name == name { result.append(child) }
            result.append(contentsOf: child.all(name))
        }
        return result
    }

    /// Lấy thuộc tính, chấp nhận cả dạng có tiền tố namespace (vd. "opf:role").
    func attribute(_ key: String) -> String? {
        if let value = attributes[key] { return value }
        return attributes.first { $0.key.hasSuffix(":" + key) }?.value
    }
}

final class MiniXMLParser: NSObject, XMLParserDelegate {
    private var stack: [MiniXMLNode] = []
    private var root: MiniXMLNode?

    static func parse(_ data: Data) -> MiniXMLNode? {
        let delegate = MiniXMLParser()
        let parser = XMLParser(data: data)
        parser.shouldProcessNamespaces = true
        parser.shouldReportNamespacePrefixes = false
        // Bảo mật: không tải thực thể bên ngoài (chống tấn công XXE).
        parser.shouldResolveExternalEntities = false
        parser.delegate = delegate
        _ = parser.parse()
        return delegate.root
    }

    func parser(_ parser: XMLParser,
                didStartElement elementName: String,
                namespaceURI: String?,
                qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]) {
        let node = MiniXMLNode(name: elementName, attributes: attributeDict)
        if let parent = stack.last {
            parent.children.append(node)
        } else if root == nil {
            root = node
        }
        stack.append(node)
    }

    func parser(_ parser: XMLParser,
                didEndElement elementName: String,
                namespaceURI: String?,
                qualifiedName qName: String?) {
        _ = stack.popLast()
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        stack.last?.text += string
    }
}
