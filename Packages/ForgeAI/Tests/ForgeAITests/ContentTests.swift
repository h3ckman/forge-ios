// SPDX-License-Identifier: MPL-2.0
import ForgeAI
import Foundation
import Testing

@Suite("Shipped content")
struct ContentTests {
    let feature = try! FillTemplateFeature.bundled()

    @Test func instructionSetLoadsAndItsExamplesFitItsSchemas() throws {
        let set = feature.instructionSet
        #expect(set.id == FillTemplateFeature.id)
        #expect(set.problems() == [])
        #expect(set.systemPrompt(assistance: "help").contains("AI level: Help"))
        #expect(set.systemPrompt(assistance: "lead").contains("AI level: Lead"))
    }

    @Test func outputSchemaOffersExactlyTheCatalogsTemplates() {
        let ids = feature.instructionSet.output["properties"]?["templateId"]?["enum"]?.arrayValue?.compactMap(\.stringValue)
        #expect(ids == feature.catalog.templates.map(\.id) + ["none"])
    }

    @Test func everyToolHasAHandler() {
        #expect(Set(feature.instructionSet.tools.map(\.name)) == Set(feature.tools.handlers.keys))
    }

    @Test func templateDefaultsSitInsideTheirRangesAndPassTheirRules() {
        for template in feature.catalog.templates {
            for p in template.parameters {
                if let n = p.defaultValue.number {
                    #expect(n >= (p.min ?? n) && n <= (p.max ?? n), "\(template.id).\(p.name)")
                }
                if case .option(let o) = p.defaultValue { #expect(p.options.contains(o), "\(template.id).\(p.name)") }
            }
            #expect(FilledTemplate(template: template, proposal: nil).problems == [], "\(template.id)")
        }
    }

    @Test func exampleInputsAndEvalInputsFitTheInputSchema() throws {
        let evals = try ForgeAIContent.evalSet(FillTemplateFeature.id)
        #expect(evals.cases.count >= 10)
        for evalCase in evals.cases {
            #expect(JSONSchema.validate(feature.completing(evalCase.input), against: feature.instructionSet.input) == [], "\(evalCase.id)")
        }
    }

    @Test func evalChecksNameRealTemplatesAndParameters() throws {
        let evals = try ForgeAIContent.evalSet(FillTemplateFeature.id)
        for evalCase in evals.cases {
            let templates = evalCase.checks.compactMap { if case .template(let ids) = $0 { ids } else { nil } }.flatMap { $0 }
            for id in templates where id != "none" { #expect(feature.catalog[id] != nil, "\(evalCase.id): \(id)") }
            for check in evalCase.checks {
                if case .parameter(let name, _, _, _, _) = check {
                    #expect(templates.contains { feature.catalog[$0]?.parameter(name) != nil }, "\(evalCase.id): \(name)")
                }
            }
        }
    }
}
