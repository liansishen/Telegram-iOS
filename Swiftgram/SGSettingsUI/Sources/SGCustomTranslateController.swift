import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramPresentationData
import ItemListUI
import PresentationDataUtils
import AccountContext
import SGSimpleSettings
import SGStrings
import SGGTranslate

private enum SGCustomTranslateSection: Int32 {
    case service
    case endpoint
    case prompt
    case actions
}

private final class SGCustomTranslateArguments {
    let toggleEnabled: (Bool) -> Void
    let updateApiUrl: (String) -> Void
    let updateApiKey: (String) -> Void
    let updateModel: (String) -> Void
    let updatePrompt: (String) -> Void
    let testConnection: () -> Void
    let resetDefaults: () -> Void

    init(
        toggleEnabled: @escaping (Bool) -> Void,
        updateApiUrl: @escaping (String) -> Void,
        updateApiKey: @escaping (String) -> Void,
        updateModel: @escaping (String) -> Void,
        updatePrompt: @escaping (String) -> Void,
        testConnection: @escaping () -> Void,
        resetDefaults: @escaping () -> Void
    ) {
        self.toggleEnabled = toggleEnabled
        self.updateApiUrl = updateApiUrl
        self.updateApiKey = updateApiKey
        self.updateModel = updateModel
        self.updatePrompt = updatePrompt
        self.testConnection = testConnection
        self.resetDefaults = resetDefaults
    }
}

private enum SGCustomTranslateEntry: ItemListNodeEntry {
    case enableCustomAI(id: Int, text: String, value: Bool)
    case serviceNotice(id: Int, text: String)

    case endpointHeader(id: Int, text: String)
    case apiUrl(id: Int, title: String, text: String, placeholder: String)
    case apiKey(id: Int, title: String, text: String, placeholder: String)
    case model(id: Int, title: String, text: String, placeholder: String)
    case endpointNotice(id: Int, text: String)

    case promptHeader(id: Int, text: String)
    case customPrompt(id: Int, text: String, placeholder: String)
    case promptNotice(id: Int, text: String)

    case testConnection(id: Int, text: String, isTesting: Bool)
    case resetDefaults(id: Int, text: String)

    var section: ItemListSectionId {
        switch self {
        case .enableCustomAI, .serviceNotice:
            return SGCustomTranslateSection.service.rawValue
        case .endpointHeader, .apiUrl, .apiKey, .model, .endpointNotice:
            return SGCustomTranslateSection.endpoint.rawValue
        case .promptHeader, .customPrompt, .promptNotice:
            return SGCustomTranslateSection.prompt.rawValue
        case .testConnection, .resetDefaults:
            return SGCustomTranslateSection.actions.rawValue
        }
    }

    var stableId: Int {
        switch self {
        case let .enableCustomAI(id, _, _),
             let .serviceNotice(id, _),
             let .endpointHeader(id, _),
             let .apiUrl(id, _, _, _),
             let .apiKey(id, _, _, _),
             let .model(id, _, _, _),
             let .endpointNotice(id, _),
             let .promptHeader(id, _),
             let .customPrompt(id, _, _),
             let .promptNotice(id, _),
             let .testConnection(id, _, _),
             let .resetDefaults(id, _):
            return id
        }
    }

    static func <(lhs: SGCustomTranslateEntry, rhs: SGCustomTranslateEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SGCustomTranslateArguments
        switch self {
        case let .enableCustomAI(_, text, value):
            return ItemListSwitchItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: text,
                value: value,
                enabled: true,
                maximumNumberOfLines: 0,
                sectionId: self.section,
                style: .blocks,
                updated: { updated in
                    arguments.toggleEnabled(updated)
                }
            )
        case let .serviceNotice(_, text),
             let .endpointNotice(_, text),
             let .promptNotice(_, text):
            return ItemListTextItem(
                presentationData: presentationData,
                text: .plain(text),
                sectionId: self.section
            )
        case let .endpointHeader(_, text),
             let .promptHeader(_, text):
            return ItemListSectionHeaderItem(
                presentationData: presentationData,
                text: text,
                sectionId: self.section
            )
        case let .apiUrl(_, title, text, placeholder):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: title, textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: text,
                placeholder: placeholder,
                type: .regular(capitalization: false, autocorrection: false),
                spacing: 10.0,
                clearType: .always,
                sectionId: self.section,
                textUpdated: { updated in
                    arguments.updateApiUrl(updated)
                },
                action: {}
            )
        case let .apiKey(_, title, text, placeholder):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: title, textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: text,
                placeholder: placeholder,
                type: .regular(capitalization: false, autocorrection: false),
                spacing: 10.0,
                clearType: .always,
                sectionId: self.section,
                textUpdated: { updated in
                    arguments.updateApiKey(updated)
                },
                action: {}
            )
        case let .model(_, title, text, placeholder):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: title, textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: text,
                placeholder: placeholder,
                type: .regular(capitalization: false, autocorrection: false),
                spacing: 10.0,
                clearType: .always,
                sectionId: self.section,
                textUpdated: { updated in
                    arguments.updateModel(updated)
                },
                action: {}
            )
        case let .customPrompt(_, text, placeholder):
            return ItemListMultilineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                text: text,
                placeholder: placeholder,
                maxLength: nil,
                sectionId: self.section,
                style: .blocks,
                capitalization: false,
                autocorrection: false,
                minimalHeight: 88.0,
                textUpdated: { updated in
                    arguments.updatePrompt(updated)
                }
            )
        case let .testConnection(_, text, isTesting):
            return ItemListActionItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: text,
                kind: isTesting ? .disabled : .generic,
                alignment: .natural,
                sectionId: self.section,
                style: .blocks,
                action: {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    arguments.testConnection()
                }
            )
        case let .resetDefaults(_, text):
            return ItemListActionItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: text,
                kind: .destructive,
                alignment: .natural,
                sectionId: self.section,
                style: .blocks,
                action: {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    arguments.resetDefaults()
                }
            )
        }
    }
}

private struct SGCustomTranslateState: Equatable {
    var isEnabled: Bool
    var apiUrl: String
    var apiKey: String
    var model: String
    var customPrompt: String
    var isTesting: Bool
}

private func buildCustomTranslateEntries(
    presentationData: PresentationData,
    state: SGCustomTranslateState
) -> [SGCustomTranslateEntry] {
    let lang = presentationData.strings.baseLanguageCode
    var entries: [SGCustomTranslateEntry] = []
    var id = 0
    func nextId() -> Int {
        id += 1
        return id
    }

    entries.append(.enableCustomAI(
        id: nextId(),
        text: i18n("Settings.Translation.CustomAI.Enable", lang),
        value: state.isEnabled
    ))
    entries.append(.serviceNotice(
        id: nextId(),
        text: i18n("Settings.Translation.CustomAI.EnableNotice", lang)
    ))

    entries.append(.endpointHeader(
        id: nextId(),
        text: i18n("Settings.Translation.CustomAI.EndpointHeader", lang)
    ))
    entries.append(.apiUrl(
        id: nextId(),
        title: i18n("Settings.Translation.CustomAI.ApiUrl", lang),
        text: state.apiUrl,
        placeholder: "https://api.openai.com/v1/chat/completions"
    ))
    entries.append(.apiKey(
        id: nextId(),
        title: i18n("Settings.Translation.CustomAI.ApiKey", lang),
        text: state.apiKey,
        placeholder: "sk-..."
    ))
    entries.append(.model(
        id: nextId(),
        title: i18n("Settings.Translation.CustomAI.Model", lang),
        text: state.model,
        placeholder: "gpt-4o-mini"
    ))
    entries.append(.endpointNotice(
        id: nextId(),
        text: i18n("Settings.Translation.CustomAI.EndpointNotice", lang)
    ))

    entries.append(.promptHeader(
        id: nextId(),
        text: i18n("Settings.Translation.CustomAI.PromptHeader", lang)
    ))
    entries.append(.customPrompt(
        id: nextId(),
        text: state.customPrompt,
        placeholder: i18n("Settings.Translation.CustomAI.PromptPlaceholder", lang)
    ))
    entries.append(.promptNotice(
        id: nextId(),
        text: i18n("Settings.Translation.CustomAI.PromptNotice", lang)
    ))

    entries.append(.testConnection(
        id: nextId(),
        text: state.isTesting ? i18n("Settings.Translation.CustomAI.Testing", lang) : i18n("Settings.Translation.CustomAI.Test", lang),
        isTesting: state.isTesting
    ))
    entries.append(.resetDefaults(
        id: nextId(),
        text: i18n("Settings.Translation.CustomAI.Reset", lang)
    ))

    return entries
}

private func formatCustomAIError(_ error: CustomAITranslateError) -> String {
    switch error {
    case .invalidUrl:
        return "Invalid API URL"
    case .emptyApiKey:
        return "API Key is empty"
    case .emptyModel:
        return "Model name is empty"
    case let .network(message):
        return "Network error: \(message)"
    case let .httpStatus(code, body):
        return "HTTP \(code): \(body)"
    case let .invalidResponse(message):
        return "Invalid response: \(message)"
    }
}

private final class DisposableHolder {
    let disposable = MetaDisposable()
    deinit {
        self.disposable.dispose()
    }
}

public func sgCustomTranslateController(context: AccountContext, onBackendChanged: (() -> Void)? = nil) -> ViewController {
    let settings = SGSimpleSettings.shared
    let initialState = SGCustomTranslateState(
        isEnabled: settings.translationBackendEnum == .customAI,
        apiUrl: settings.customTranslateApiUrl,
        apiKey: settings.customTranslateApiKey,
        model: settings.customTranslateModel,
        customPrompt: settings.customTranslatePrompt,
        isTesting: false
    )
    let statePromise = ValuePromise(initialState, ignoreRepeated: true)
    let stateValue = Atomic(value: initialState)
    let updateState: ((SGCustomTranslateState) -> SGCustomTranslateState) -> Void = { f in
        statePromise.set(stateValue.modify { f($0) })
    }

    var presentControllerImpl: ((ViewController) -> Void)?
    let testHolder = DisposableHolder()

    let arguments = SGCustomTranslateArguments(
        toggleEnabled: { enabled in
            SGSimpleSettings.shared.translationBackend = enabled
                ? SGSimpleSettings.TranslationBackend.customAI.rawValue
                : SGSimpleSettings.TranslationBackend.default.rawValue
            updateState { state in
                var updated = state
                updated.isEnabled = enabled
                return updated
            }
            onBackendChanged?()
        },
        updateApiUrl: { value in
            SGSimpleSettings.shared.customTranslateApiUrl = value
            updateState { state in
                var updated = state
                updated.apiUrl = value
                return updated
            }
        },
        updateApiKey: { value in
            SGSimpleSettings.shared.customTranslateApiKey = value
            updateState { state in
                var updated = state
                updated.apiKey = value
                return updated
            }
        },
        updateModel: { value in
            SGSimpleSettings.shared.customTranslateModel = value
            updateState { state in
                var updated = state
                updated.model = value
                return updated
            }
        },
        updatePrompt: { value in
            SGSimpleSettings.shared.customTranslatePrompt = value
            updateState { state in
                var updated = state
                updated.customPrompt = value
                return updated
            }
        },
        testConnection: {
            let current = stateValue.with { $0 }
            guard !current.isTesting else {
                return
            }
            updateState { state in
                var updated = state
                updated.isTesting = true
                return updated
            }
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            let lang = presentationData.strings.baseLanguageCode
            let disposable = (customAITranslateDetailed(
                text: "Hello, Telegram! This is a translation test.",
                toLang: lang,
                apiUrl: current.apiUrl,
                apiKey: current.apiKey,
                model: current.model,
                customPrompt: current.customPrompt
            ) |> deliverOnMainQueue).startStrict(next: { result in
                updateState { state in
                    var updated = state
                    updated.isTesting = false
                    return updated
                }
                let alert = textAlertController(
                    context: context,
                    title: i18n("Settings.Translation.CustomAI.TestSuccessTitle", lang),
                    text: result,
                    actions: [
                        TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})
                    ]
                )
                presentControllerImpl?(alert)
            }, error: { error in
                updateState { state in
                    var updated = state
                    updated.isTesting = false
                    return updated
                }
                let alert = textAlertController(
                    context: context,
                    title: i18n("Settings.Translation.CustomAI.TestFailedTitle", lang),
                    text: formatCustomAIError(error),
                    actions: [
                        TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})
                    ]
                )
                presentControllerImpl?(alert)
            })
            testHolder.disposable.set(disposable)
        },
        resetDefaults: {
            let defaultUrl = "https://api.openai.com/v1/chat/completions"
            let defaultModel = "gpt-4o-mini"
            SGSimpleSettings.shared.customTranslateApiUrl = defaultUrl
            SGSimpleSettings.shared.customTranslateApiKey = ""
            SGSimpleSettings.shared.customTranslateModel = defaultModel
            SGSimpleSettings.shared.customTranslatePrompt = ""
            updateState { state in
                var updated = state
                updated.apiUrl = defaultUrl
                updated.apiKey = ""
                updated.model = defaultModel
                updated.customPrompt = ""
                return updated
            }
        }
    )

    let signal = combineLatest(statePromise.get(), context.sharedContext.presentationData)
    |> map { state, presentationData -> (ItemListControllerState, (ItemListNodeState, Any)) in
        let entries = buildCustomTranslateEntries(presentationData: presentationData, state: state)
        let controllerState = ItemListControllerState(
            presentationData: ItemListPresentationData(presentationData),
            title: .text(i18n("Settings.Translation.CustomAI.Title", presentationData.strings.baseLanguageCode)),
            leftNavigationButton: nil,
            rightNavigationButton: nil,
            backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back)
        )
        let listState = ItemListNodeState(
            presentationData: ItemListPresentationData(presentationData),
            entries: entries,
            style: .blocks,
            ensureVisibleItemTag: nil,
            initialScrollToItem: nil
        )
        return (controllerState, (listState, arguments))
    }

    let controller = ItemListController(context: context, state: signal)
    presentControllerImpl = { [weak controller] c in
        controller?.present(c, in: .window(.root))
    }
    return controller
}
