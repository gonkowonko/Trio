import SwiftUI

struct ContactImageDetailView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) var colorScheme
    @Environment(AppState.self) var appState

    @ObservedObject var state: ContactImage.StateModel

    @State private var contactImageEntry: ContactImageEntry
    @State private var initialContactImageEntry: ContactImageEntry

    init(entry: ContactImageEntry, state: ContactImage.StateModel) {
        self.state = state
        _contactImageEntry = State(initialValue: entry)
        _initialContactImageEntry = State(initialValue: entry)
    }

    var body: some View {
        VStack {
            HStack {
                Spacer()
                ZStack {
                    Circle()
                        .fill(.black)
                        .foregroundColor(.white)
                        .frame(width: 100, height: 100)
                    Image(uiImage: ContactPicture.getImage(contact: contactImageEntry, state: state.state))
                        .resizable()
                        .frame(width: 100, height: 100)
                        .clipShape(Circle())
                    Circle()
                        .stroke(lineWidth: 2)
                        .foregroundColor(colorScheme == .dark ? .white : .black)
                        .frame(width: 100, height: 100)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Contact image preview"))
                Spacer()
            }
            .padding(.top, 80)
            .padding(.bottom)

            Form {
                Section(
                    header: Text("Contact Name"),
                    content: {
                        TextField("Enter Name (Optional)", text: $contactImageEntry.name)
                    }
                ).listRowBackground(Color.chart)

                Section(header: Text("Style")) {
                    Picker("Layout", selection: $contactImageEntry.layout) {
                        ForEach(ContactImageLayout.allCases, id: \.id) { layout in
                            Text(layout.displayName).tag(layout)
                        }
                    }.onChange(of: contactImageEntry.layout, { oldLayout, newLayout in
                        if oldLayout != newLayout, newLayout == .split {
                            contactImageEntry.top = .glucose
                        } else if newLayout != .bobble {
                            contactImageEntry.top = .none
                        }
                    })

                    if contactImageEntry.layout.usesCustomValues {
                        Toggle("High Contrast Mode", isOn: $contactImageEntry.hasHighContrast)
                    }
                }.listRowBackground(Color.chart)

                if contactImageEntry.layout == .bobble {
                    Section(header: Text("Glucose Bobble Options")) {
                        colorModePicker
                        Toggle("Show Minutes Since Reading", isOn: $contactImageEntry.bobbleShowMinutesAgo)
                        Toggle("Show Delta", isOn: $contactImageEntry.bobbleShowDelta)
                    }.listRowBackground(Color.chart)
                }

                // GLUCOSE-TREND-CONTACT: fixed design; only the background applies (outside the disc).
                if contactImageEntry.layout == .glucoseTrend {
                    Section(
                        header: Text("Glucose Trend Options"),
                        footer: Text(
                            "A trend arrow over the glucose reading, both in the glucose colour, on a dark disc. Two arrows mean a fast change. It fades as the reading ages and shows dashes after 20 minutes."
                        )
                    ) {
                        backgroundModePicker
                    }.listRowBackground(Color.chart)
                }

                // GLUCOSE-FILLED-CONTACT: fixed design; only the background applies (outside the disc).
                if contactImageEntry.layout == .glucoseFilled {
                    Section(
                        header: Text("Glucose Trend Filled Options"),
                        footer: Text(
                            "A white trend arrow over the glucose reading, on a disc filled with the glucose colour. Two arrows mean a fast change. It fades as the reading ages and shows dashes after 20 minutes."
                        )
                    ) {
                        backgroundModePicker
                    }.listRowBackground(Color.chart)
                }

                // BASAL-CONTACT: fixed design; only the background applies (outside the disc).
                if contactImageEntry.layout == .basal {
                    Section(
                        header: Text("Basal Options"),
                        footer: Text(
                            "The basal rate the pump is delivering, in blue, on a dark disc. A manual temp basal shows a hand in amber with the time it ends; a suspended pump shows red."
                        )
                    ) {
                        backgroundModePicker
                    }.listRowBackground(Color.chart)
                }

                // IOB-COB-CONTACT: fixed design; only the background applies (outside the disc).
                if contactImageEntry.layout == .iobCob {
                    Section(
                        header: Text("IOB/COB Options"),
                        footer: Text(
                            "Insulin on board in blue over carbs on board in amber, with units, on a dark disc. A value of 0 is shown in grey."
                        )
                    ) {
                        backgroundModePicker
                    }.listRowBackground(Color.chart)
                }

                // LOOP-CONTACT: the colour and time are fixed; only the background applies (LOOP-DISC: outside the disc).
                if contactImageEntry.layout == .loopStatus {
                    Section(
                        header: Text("Loop Status Options"),
                        footer: Text(
                            "The image in the loop state's colour (green, amber, red, as the Home loop pill), with a phone icon over the time the loop last ran."
                        )
                    ) {
                        backgroundModePicker
                    }.listRowBackground(Color.chart)
                }

                if contactImageEntry.layout.usesCustomValues {
                    Section(header: Text("Display Values")) {
                        Picker("Top Value", selection: $contactImageEntry.top) {
                            ForEach(ContactImageValue.allCases, id: \.id) { value in
                                Text(value.displayName).tag(value)
                            }
                        }

                        if contactImageEntry.layout == .default {
                            Picker("Primary", selection: $contactImageEntry.primary) {
                                ForEach(ContactImageValue.allCases, id: \.id) { value in
                                    Text(value.displayName).tag(value)
                                }
                            }
                        }

                        Picker("Bottom Value", selection: $contactImageEntry.bottom) {
                            ForEach(ContactImageValue.allCases, id: \.id) { value in
                                Text(value.displayName).tag(value)
                            }
                        }
                    }.listRowBackground(Color.chart)

                    // Ring Settings Section
                    Section(header: Text("Ring Settings")) {
                        Picker("Ring Type", selection: $contactImageEntry.ring) {
                            ForEach(ContactImageLargeRing.allCases, id: \.self) { ring in
                                Text(ring.displayName).tag(ring)
                            }
                        }

                        if contactImageEntry.ring != .none {
                            Picker("Ring Width", selection: $contactImageEntry.ringWidth) {
                                ForEach(ContactImageEntry.RingWidth.allCases, id: \.self) { width in
                                    Text(width.displayName).tag(width)
                                }
                            }
                            Picker("Ring Gap", selection: $contactImageEntry.ringGap) {
                                ForEach(ContactImageEntry.RingGap.allCases, id: \.self) { gap in
                                    Text(gap.displayName).tag(gap)
                                }
                            }
                        }
                    }.listRowBackground(Color.chart)

                    // Font Settings Section
                    Section(header: Text("Font Settings")) {
                        backgroundModePicker
                        colorModePicker
                        fontSizePicker
                        if contactImageEntry.layout == .split {
                            secondaryFontSizePicker
                        }
                        fontWeightPicker
                        fontWidthPicker
                    }.listRowBackground(Color.chart)
                }
            }
        }
        .navigationTitle("Edit Contact Items")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) { stickySaveButton }
        .listSectionSpacing(10)
        .padding(.top, 30)
        .ignoresSafeArea(edges: .top)
        .scrollContentBackground(.hidden)
        .background(appState.trioBackgroundColor(for: colorScheme))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(
                    action: {
                        state.isHelpSheetPresented.toggle()
                    },
                    label: {
                        Image(systemName: "questionmark.circle").accessibilityLabel(Text("More information"))
                    }
                )
            }
        }
        .sheet(isPresented: $state.isHelpSheetPresented) {
            ContactImageHelpView(state: state, helpSheetDetent: $state.helpSheetDetent)
        }
    }

    private func saveChanges() {
        Task {
            await state.updateContact(with: contactImageEntry)
            dismiss()
        }
    }

    var stickySaveButton: some View {
        var isUnchanged: Bool { initialContactImageEntry == contactImageEntry }

        return ZStack {
            Rectangle()
                .frame(height: 65)
                .foregroundStyle(colorScheme == .dark ? Color.bgDarkerDarkBlue : Color.white)
                .background(.thinMaterial)
                .opacity(0.8)
                .clipShape(Rectangle())
                .ignoresSafeArea(edges: .horizontal)

            Button(action: {
                saveChanges()
            }, label: {
                Text("Save")
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(10)
            })
                .containerRelativeFrame(.horizontal) { width, _ in width * 0.9 }
                .background(isUnchanged ? Color(.systemGray4) : Color(.systemBlue))
                .disabled(isUnchanged)
                .tint(.white)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .padding(5)
        }
    }

    private var backgroundModePicker: some View {
        Picker("Background", selection: $contactImageEntry.backgroundMode) {
            ForEach(ContactImageEntry.BackgroundMode.allCases, id: \.self) { mode in
                Text(mode.displayName).tag(mode)
            }
        }
    }

    private var colorModePicker: some View {
        Picker("Color Mode", selection: $contactImageEntry.colorMode) {
            ForEach(ContactImageEntry.ColorMode.allCases, id: \.self) { mode in
                Text(mode.displayName).tag(mode)
            }
        }
    }

    private var fontSizePicker: some View {
        Picker("Font Size", selection: $contactImageEntry.fontSize) {
            ForEach(ContactImageEntry.FontSize.allCases, id: \.self) { size in
                Text(size.displayName).tag(size)
            }
        }
    }

    private var secondaryFontSizePicker: some View {
        Picker("Secondary Font Size", selection: $contactImageEntry.secondaryFontSize) {
            ForEach(ContactImageEntry.FontSize.allCases, id: \.self) { size in
                Text(size.displayName).tag(size)
            }
        }
    }

    private var fontWeightPicker: some View {
        Picker("Font Weight", selection: $contactImageEntry.fontWeight) {
            ForEach(
                [Font.Weight.light, Font.Weight.regular, Font.Weight.medium, Font.Weight.bold, Font.Weight.black],
                id: \.self
            ) { weight in
                Text("\(weight.displayName)".capitalized).tag(weight)
            }
        }
    }

    private var fontWidthPicker: some View {
        Picker("Font Width", selection: $contactImageEntry.fontWidth) {
            ForEach(
                [Font.Width.standard, Font.Width.expanded],
                id: \.self
            ) { width in
                Text("\(width.displayName)".capitalized).tag(width)
            }
        }
    }
}
