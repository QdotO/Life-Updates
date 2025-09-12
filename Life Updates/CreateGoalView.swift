//
//  CreateGoalView.swift
//  Life Updates
//
//  Created by Quincy Obeng on 9/11/25.
//

import SwiftUI
import SwiftData

struct CreateGoalView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var viewModel: CreateGoalViewModel
    let onCreated: (() -> Void)?
    
    init(onCreated: (() -> Void)? = nil) {
        let schema = Schema([TrackingGoal.self, Question.self, Schedule.self, DataPoint.self])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [modelConfiguration])
        self._viewModel = State(initialValue: CreateGoalViewModel(modelContext: container.mainContext))
        self.onCreated = onCreated
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Progress indicator
                ProgressView(value: viewModel.currentStep.progress)
                    .progressViewStyle(.linear)
                    .padding()
                
                // Step content
                ScrollView {
                    Group {
                        switch viewModel.currentStep {
                        case .details:
                            goalDetailsStep
                        case .questions:
                            questionsStep
                        case .schedule:
                            scheduleStep
                        case .review:
                            reviewStep
                        }
                    }
                    .padding()
                }
                
                // Navigation buttons
                HStack {
                    if viewModel.currentStep != .details {
                        Button("Back") {
                            viewModel.previousStep()
                        }
                        .buttonStyle(.bordered)
                    }
                    
                    Spacer()
                    
                    Button(viewModel.currentStep == .review ? "Create Goal" : "Next") {
                        if viewModel.currentStep == .review {
                            Task {
                                await viewModel.createGoal()
                                if viewModel.errorMessage == nil {
                                    onCreated?()
                                    dismiss()
                                }
                            }
                        } else {
                            viewModel.nextStep()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!viewModel.canProceed)
                    .loading(viewModel.isCreating)
                }
                .padding()
            }
            .navigationTitle("New Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                viewModel = CreateGoalViewModel(modelContext: modelContext)
            }
        }
        .alert("Error", isPresented: .constant(viewModel.errorMessage != nil)) {
            Button("OK") {
                viewModel.errorMessage = nil
            }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }
    
    private var goalDetailsStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Goal Details")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Text("What would you like to track?")
                .font(.headline)
                .foregroundStyle(.secondary)
            
            VStack(alignment: .leading, spacing: 16) {
                LabeledContent("Title") {
                    TextField("e.g., Daily Water Intake", text: $viewModel.title)
                        .textFieldStyle(.roundedBorder)
                }
                
                LabeledContent("Description") {
                    TextField("Optional description", text: $viewModel.description, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(3...6)
                }
                
                LabeledContent("Category") {
                    Picker("Category", selection: $viewModel.selectedCategory) {
                        ForEach(TrackingCategory.allCases, id: \.self) { category in
                            Label(category.displayName, systemImage: category.iconName)
                                .tag(category)
                        }
                    }
                    .pickerStyle(.menu)
                }
            }
        }
    }
    
    private var questionsStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Questions")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Text("What questions should we ask you?")
                .font(.headline)
                .foregroundStyle(.secondary)
            
            LazyVStack(spacing: 12) {
                ForEach(viewModel.questions.indices, id: \.self) { index in
                    QuestionBuilderCard(question: $viewModel.questions[index]) {
                        viewModel.removeQuestion(at: index)
                    }
                }
                
                Button("Add Question", systemImage: "plus") {
                    viewModel.addQuestion()
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
    
    private var scheduleStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Schedule")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Text("When should we ask these questions?")
                .font(.headline)
                .foregroundStyle(.secondary)
            
            ScheduleConfigView(schedule: $viewModel.schedule)
        }
    }
    
    private var reviewStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Review")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Text("Review your tracking goal")
                .font(.headline)
                .foregroundStyle(.secondary)
            
            VStack(alignment: .leading, spacing: 16) {
                LabeledContent("Title", value: viewModel.title)
                LabeledContent("Category", value: viewModel.selectedCategory.displayName)
                LabeledContent("Questions", value: "\(viewModel.questions.count) questions")
                LabeledContent("Frequency", value: viewModel.schedule.frequency.rawValue.capitalized)
            }
            .padding()
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
}

// MARK: - Supporting Views

struct QuestionRowView: View {
    @Binding var question: QuestionDraft
    let onDelete: () -> Void
    
    var body: some View {
        QuestionBuilderCard(question: $question, onDelete: onDelete)
    }
}

// New: Two-step question builder with live visualizer
struct QuestionBuilderCard: View {
    @Binding var question: QuestionDraft
    let onDelete: () -> Void
    
    @State private var step: Int = 0 // 0 = text, 1 = input style
    @State private var optionText: String = ""
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Question")
                    .font(.headline)
                Spacer()
                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
            }
            
            if step == 0 {
                VStack(alignment: .leading, spacing: 10) {
                    TextField("e.g., How many glasses of water?", text: $question.text, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(1...3)
                    
                    HStack {
                        Spacer()
                        Button("Next") { withAnimation { step = 1 } }
                            .buttonStyle(.borderedProminent)
                            .disabled(question.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    Picker("Input Style", selection: $question.responseType) {
                        ForEach(ResponseType.allCases, id: \.self) { type in
                            Text(label(for: type)).tag(type)
                        }
                    }
                    .pickerStyle(.menu)
                    
                    configFields
                    
                    Divider()
                    Text("Preview")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    preview
                    
                    HStack {
                        Button("Back") { withAnimation { step = 0 } }
                            .buttonStyle(.bordered)
                        Spacer()
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    
    @ViewBuilder
    private var configFields: some View {
        switch question.responseType {
        case .numeric:
            HStack(spacing: 12) {
                TextField("Min", value: $question.minValue, format: .number)
                    .textFieldStyle(.roundedBorder)
                    #if os(iOS) || targetEnvironment(macCatalyst)
                    .keyboardType(.decimalPad)
                    #endif
                TextField("Max", value: $question.maxValue, format: .number)
                    .textFieldStyle(.roundedBorder)
                    #if os(iOS) || targetEnvironment(macCatalyst)
                    .keyboardType(.decimalPad)
                    #endif
                TextField("Placeholder", text: Binding($question.placeholder, replacingNilWith: ""))
                    .textFieldStyle(.roundedBorder)
            }
        case .scale, .slider:
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    TextField("Min", value: $question.minValue, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: question.minValue) { _, newMin in
                            // If max exists and is below or equal to min, nudge it up to keep a valid range
                            if let min = newMin, let max = question.maxValue, max <= min {
                                question.maxValue = min + 1
                            }
                        }
                    TextField("Max", value: $question.maxValue, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: question.maxValue) { _, newMax in
                            if let max = newMax, let min = question.minValue, max <= min {
                                question.minValue = max - 1
                            }
                        }
                }
                if let min = question.minValue, let max = question.maxValue, max <= min {
                    Text("Max must be greater than Min.")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        case .boolean:
            Text("No extra configuration")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .text:
            TextField("Placeholder", text: Binding($question.placeholder, replacingNilWith: ""))
                .textFieldStyle(.roundedBorder)
        case .multipleChoice:
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    TextField("Add option", text: $optionText)
                        .textFieldStyle(.roundedBorder)
                    Button("Add") {
                        let trimmed = optionText.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        question.options.append(trimmed)
                        optionText = ""
                    }
                }
                if !question.options.isEmpty {
                    FlowLayout(alignment: .leading) {
                        ForEach(question.options, id: \.self) { opt in
                            HStack(spacing: 6) {
                                Text(opt).padding(.horizontal, 10).padding(.vertical, 6).background(Color(.systemGray5)).clipShape(Capsule())
                                Button(action: { question.options.removeAll { $0 == opt } }) {
                                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        case .time:
            Text("No extra configuration")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
    
    @ViewBuilder
    private var preview: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(question.text)
                .font(.headline)
                .lineLimit(nil)
            
            switch question.responseType {
            case .numeric:
                TextField(question.placeholder ?? "Enter a number", text: .constant(""))
                    .textFieldStyle(.roundedBorder)
                    .disabled(true)
            case .scale, .slider:
                // Use safe bounds so the Slider never initializes with an invalid range
                let (lower, upper) = safeBounds(min: question.minValue, max: question.maxValue)
                let mid = (lower + upper) / 2
                Slider(value: .constant(mid), in: lower...upper, step: 1)
                    .disabled(true)
            case .boolean:
                Toggle("", isOn: .constant(false)).labelsHidden().disabled(true)
            case .text:
                TextField(question.placeholder ?? "Enter text", text: .constant(""))
                    .textFieldStyle(.roundedBorder)
                    .disabled(true)
            case .multipleChoice:
                if question.options.isEmpty {
                    Text("Add options to preview")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    FlowLayout(alignment: .leading) {
                        ForEach(question.options, id: \.self) { opt in
                            Text(opt)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color(.systemGray5))
                                .clipShape(Capsule())
                        }
                    }
                }
            case .time:
                DatePicker("", selection: .constant(Date()), displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .disabled(true)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    
    // Ensure we never pass an invalid range (min >= max) to SwiftUI Slider while editing.
    // Defaults to 1...10; if only min is set, choose max = min + 1; if max <= min, bump max.
    private func safeBounds(min: Double?, max: Double?) -> (Double, Double) {
        let lower = min ?? 1
        let proposedUpper = max ?? (min != nil ? lower + 1 : 10)
        let upper = proposedUpper > lower ? proposedUpper : (lower + 1)
        return (lower, upper)
    }
    
    private func label(for type: ResponseType) -> String {
        switch type {
        case .numeric: return "Numeric"
        case .scale: return "Scale"
        case .boolean: return "Yes/No"
        case .multipleChoice: return "Multiple Choice"
        case .text: return "Text"
        case .time: return "Time"
        case .slider: return "Slider"
        }
    }
}

// Lightweight flow layout for chips
struct FlowLayout<Content: View>: View {
    let alignment: HorizontalAlignment
    let content: () -> Content
    
    init(alignment: HorizontalAlignment = .leading, @ViewBuilder content: @escaping () -> Content) {
        self.alignment = alignment
        self.content = content
    }
    
    var body: some View {
        var width = CGFloat.zero
        var height = CGFloat.zero
        
        return GeometryReader { geometry in
            ZStack(alignment: Alignment(horizontal: alignment, vertical: .top)) {
                content()
                    .alignmentGuide(.leading) { d in
                        if (abs(width - d.width) > geometry.size.width) {
                            width = 0
                            height -= d.height
                        }
                        let result = width
                        if d.width != 0 { width -= d.width }
                        return result
                    }
                    .alignmentGuide(.top) { d in
                        let result = height
                        if d.height != 0 { height -= d.height }
                        return result
                    }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension Binding where Value == String {
    init(_ source: Binding<String?>, replacingNilWith defaultValue: String) {
        self.init(
            get: { source.wrappedValue ?? defaultValue },
            set: { newValue in
                source.wrappedValue = newValue.isEmpty ? nil : newValue
            }
        )
    }
}

struct ScheduleConfigView: View {
    @Binding var schedule: ScheduleDraft
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            LabeledContent("Frequency") {
                Picker("Frequency", selection: $schedule.frequency) {
                    ForEach(Frequency.allCases, id: \.self) { frequency in
                        Text(frequency.rawValue.capitalized).tag(frequency)
                    }
                }
                .pickerStyle(.menu)
            }
            
            LabeledContent("Start Date") {
                DatePicker("Start Date", selection: $schedule.startDate, displayedComponents: .date)
                    .datePickerStyle(.compact)
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Reminder Times")
                    .font(.headline)
                
                ForEach(schedule.times.indices, id: \.self) { index in
                    HStack {
                        DatePicker("Time", selection: .init(
                            get: { dateFromComponents(schedule.times[index]) },
                            set: { schedule.times[index] = componentsFromDate($0) }
                        ), displayedComponents: .hourAndMinute)
                        .datePickerStyle(.compact)
                        
                        Button(action: {
                            schedule.times.remove(at: index)
                        }) {
                            Image(systemName: "minus.circle.fill")
                                .foregroundColor(.red)
                        }
                        .buttonStyle(.borderless)
                    }
                }
                
                Button("Add Time", systemImage: "plus") {
                    schedule.times.append(DateComponents(hour: 9, minute: 0))
                }
                .buttonStyle(.bordered)
            }
        }
    }
    
    private func dateFromComponents(_ components: DateComponents) -> Date {
        Calendar.current.date(from: components) ?? Date()
    }
    
    private func componentsFromDate(_ date: Date) -> DateComponents {
        Calendar.current.dateComponents([.hour, .minute], from: date)
    }
}

// MARK: - View Extensions

extension View {
    @ViewBuilder
    func loading(_ isLoading: Bool) -> some View {
        if isLoading {
            self
                .overlay {
                    ProgressView()
                        .controlSize(.small)
                }
                .disabled(true)
        } else {
            self
        }
    }
}

#Preview {
    CreateGoalView()
        .modelContainer(for: [TrackingGoal.self, Question.self, Schedule.self, DataPoint.self], inMemory: true)
}