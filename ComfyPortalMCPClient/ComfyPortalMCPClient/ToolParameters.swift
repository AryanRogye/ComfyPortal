import Foundation
import MCP
import SwiftUI

struct ToolParameter: Identifiable {
    enum Kind: String {
        case string, boolean, integer, number
    }

    let name: String
    let kind: Kind
    let description: String?
    let required: Bool
    let defaultValue: Value?

    var id: String { name }

    /// Returns nil when the schema needs the raw JSON editor.
    static func fields(for schema: Value) -> [ToolParameter]? {
        guard let object = schema.objectValue, object["type"]?.stringValue == "object",
              object["anyOf"] == nil, object["oneOf"] == nil, object["allOf"] == nil,
              object["$ref"] == nil, object["patternProperties"] == nil else { return nil }
        let required = Set(object["required"]?.arrayValue?.compactMap(\.stringValue) ?? [])
        let properties = object["properties"]?.objectValue ?? [:]
        guard required.isSubset(of: properties.keys) else { return nil }

        var fields: [ToolParameter] = []
        for (name, value) in properties {
            guard let property = value.objectValue, let type = property["type"]?.stringValue,
                  let kind = Kind(rawValue: type) else { return nil }
            fields.append(ToolParameter(
                name: name, kind: kind, description: property["description"]?.stringValue,
                required: required.contains(name), defaultValue: property["default"]
            ))
        }
        return fields.sorted {
            if $0.required != $1.required { return $0.required }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }
}

struct ToolParameterDraft {
    var text: [String: String] = [:]
    var booleans: [String: Bool] = [:]

    init(fields: [ToolParameter]) {
        for field in fields {
            if field.kind == .boolean {
                booleans[field.name] = field.defaultValue?.boolValue ?? (field.required ? false : nil)
            } else if let value = field.defaultValue {
                text[field.name] = field.kind == .string ? value.stringValue : MCPConnection.formattedJSON(value)
            }
        }
    }

    /// Encodes only supplied values and keeps numeric and Boolean JSON types intact.
    func arguments(for fields: [ToolParameter]) throws -> [String: Value] {
        var arguments: [String: Value] = [:]
        for field in fields {
            if field.kind == .boolean {
                arguments[field.name] = booleans[field.name].map(Value.bool)
            } else if let value = text[field.name], !value.isEmpty || field.kind == .string {
                switch field.kind {
                case .string:
                    arguments[field.name] = .string(value)
                case .integer:
                    guard let number = Int(value) else { throw FieldError.invalidNumber(field.name) }
                    arguments[field.name] = .int(number)
                case .number:
                    guard let number = Double(value), number.isFinite else { throw FieldError.invalidNumber(field.name) }
                    arguments[field.name] = .double(number)
                case .boolean:
                    break
                }
            } else if field.required {
                throw FieldError.missing(field.name)
            }
        }
        return arguments
    }

    private enum FieldError: LocalizedError {
        case missing(String)
        case invalidNumber(String)

        var errorDescription: String? {
            switch self {
            case .missing(let name): "Enter a value for \(name)."
            case .invalidNumber(let name): "Enter a valid number for \(name)."
            }
        }
    }
}

struct ToolParametersView: View {
    let fields: [ToolParameter]
    @Binding var draft: ToolParameterDraft

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if fields.isEmpty {
                Text("This tool takes no parameters.").foregroundStyle(.secondary)
            }
            ForEach(fields) { field in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(field.name).font(.system(.callout, design: .monospaced).weight(.semibold))
                        Text(field.kind.rawValue)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                        Spacer()
                        if field.required {
                            Text("Required").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    if let description = field.description {
                        Text(description).font(.callout).foregroundStyle(.secondary)
                    }
                    if field.kind != .boolean {
                        TextField(field.name, text: Binding(
                            get: { draft.text[field.name] ?? "" },
                            set: { draft.text[field.name] = $0 }
                        ))
                        .textFieldStyle(.roundedBorder)
                    } else if field.required {
                        Toggle(isOn: Binding(
                            get: { draft.booleans[field.name] ?? false },
                            set: { draft.booleans[field.name] = $0 }
                        )) {
                            Text(draft.booleans[field.name] == true ? "True" : "False")
                        }
                        .toggleStyle(.switch)
                        .accessibilityLabel(field.name)
                    } else {
                        Picker(field.name, selection: Binding(
                            get: { draft.booleans[field.name] },
                            set: { draft.booleans[field.name] = $0 }
                        )) {
                            Text("Omit").tag(Bool?.none)
                            Text("True").tag(Optional(true))
                            Text("False").tag(Optional(false))
                        }
                        .pickerStyle(.segmented)
                    }
                }
            }
        }
    }
}
