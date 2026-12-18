APP := dist/PRBar.app
CONTENTS := $(APP)/Contents

.PHONY: app run test
app:
	swift build -c release
	mkdir -p $(CONTENTS)/MacOS $(CONTENTS)/Resources
	cp "$$(swift build -c release --show-bin-path)/PRBar" $(CONTENTS)/MacOS/
	cp Info.plist $(CONTENTS)/
	ditto Sources/PRBar/Assets $(CONTENTS)/Resources/Assets
	codesign --force --sign - $(APP)

run: app
	open $(APP)

test:
	swift test
