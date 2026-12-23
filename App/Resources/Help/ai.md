# AI in Thingforge
AI can suggest sizes, for example when you describe a part in Create. You decide: every value AI fills in is marked **AI** and names the model, and your own measurements always win. Every feature works without AI.

## Where you'll see it
- **Describe It** on Create's home: say what you need, such as "a hook for a 20 mm rail", and **Make It**.
- **Suggest Values** on a part's page fills in the sizes it can. **Keep** or **Clear** each suggested value; typed values always win.
- In the camera, **More › AI** sets how much AI helps while you measure.

## Where it runs
Choose in Settings › AI:
- **Automatic:** Thingforge's own model once it's downloaded, else Apple's, else none.
- **Apple on device:** Apple Intelligence, on devices that have it.
- **Thingforge on-device model:** Thingforge's own model, for devices without Apple Intelligence. **Download** it once (about 1.3 GB) from the same page; **Delete from This Device** removes it.
- **No AI:** AI is off.

On-device AI is free and private: nothing you measure or describe leaves this device.

## Your own Claude account
Under Settings › AI › **Advanced**, you can use Claude with your own API key. Requests then go straight from this device to Anthropic and are billed to your account. Thingforge never sees them or your key, which stays in this device's Keychain.
