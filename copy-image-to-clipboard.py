import argparse
import io
import os.path
import PIL.Image
import win32clipboard

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("filename")
    config = parser.parse_args()

    if not os.path.exists(config.filename):
        print("Doesn't exist!")
        exit(1)

    image = PIL.Image.open(config.filename)

    image_bytes = io.BytesIO()
    image.convert("RGB").save(image_bytes, "BMP")

    win32clipboard.OpenClipboard()
    win32clipboard.EmptyClipboard()
    BMP_HEADER_SIZE = 14
    win32clipboard.SetClipboardData(win32clipboard.CF_DIB, image_bytes.getvalue()[BMP_HEADER_SIZE:])
    win32clipboard.CloseClipboard()

if __name__ == "__main__":
    main()
