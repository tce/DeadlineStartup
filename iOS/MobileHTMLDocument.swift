import Foundation
import libxml2

// Foundation's XMLDocument and XPath APIs are only available in the Mac app.
final class MobileHTMLDocument {
    let pointer: xmlDocPtr

    init(_ html: String) throws {
        let options = HTML_PARSE_NONET.rawValue | HTML_PARSE_NOERROR.rawValue | HTML_PARSE_NOWARNING.rawValue
        guard let document = html.withCString({
            htmlReadMemory($0, Int32(html.utf8.count), nil, "UTF-8", Int32(options))
        }) else {
            throw ConferenceImportError.unreadable
        }
        pointer = document
    }

    deinit { xmlFreeDoc(pointer) }

    var root: MobileHTMLNode? {
        xmlDocGetRootElement(pointer).map { MobileHTMLNode(pointer: $0, document: self) }
    }

    func nodes(forXPath xpath: String) -> [MobileHTMLNode] {
        guard let context = xmlXPathNewContext(pointer) else { return [] }
        defer { xmlXPathFreeContext(context) }
        guard let result = xpath.withCString({
            xmlXPathEvalExpression(UnsafeRawPointer($0).assumingMemoryBound(to: xmlChar.self), context)
        }) else { return [] }
        defer { xmlXPathFreeObject(result) }
        guard let nodes = result.pointee.nodesetval?.pointee, let entries = nodes.nodeTab else { return [] }
        return (0..<Int(nodes.nodeNr)).compactMap { index in
            entries[index].map { MobileHTMLNode(pointer: $0, document: self) }
        }
    }
}

struct MobileHTMLNode {
    let pointer: xmlNodePtr
    let document: MobileHTMLDocument

    var name: String? { pointer.pointee.name.map { String(cString: $0) } }
    var isText: Bool { pointer.pointee.type == XML_TEXT_NODE }
    var stringValue: String? { takeString(xmlNodeGetContent(pointer)) }

    var children: [Self] {
        var children: [Self] = []
        var current = pointer.pointee.children
        while let node = current {
            children.append(Self(pointer: node, document: document))
            current = node.pointee.next
        }
        return children
    }

    func attributeValue(_ name: String) -> String? {
        name.withCString {
            takeString(xmlGetProp(pointer, UnsafeRawPointer($0).assumingMemoryBound(to: xmlChar.self)))
        }
    }

    private func takeString(_ value: UnsafeMutablePointer<xmlChar>?) -> String? {
        guard let value else { return nil }
        defer { DeadlineStartupFreeXMLString(value) }
        return String(cString: value)
    }
}
