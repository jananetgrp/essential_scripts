#!/usr/bin/env python3
import os
import subprocess
import argparse
import sys
from datetime import datetime

TEMPLATE = {
    "src": [],
    "tests": [],
    ".github": ["workflows"],
}

FILES = {
    "README.md": "# {project_name}\n\nGenerated automatically.",
    "requirements.txt": "",
    ".gitignore": "venv/\n__pycache__/\n*.pyc\n",
    "LICENSE": f"Copyright {datetime.now().year}",
}

def create_project(project_name):
    print(f"🚀 Starting setup for project '{project_name}'...")

    try:
        # Create base directory
        if os.path.exists(project_name):
            print(f"❌ Error: Directory '{project_name}' already exists.")
            sys.exit(1)
        
        os.makedirs(project_name)
        os.chdir(project_name)
        print(f"✅ Created directory: {project_name}")

        # Create folder structure
        for folder, subfolders in TEMPLATE.items():
            os.makedirs(folder, exist_ok=True)
            for sf in subfolders:
                os.makedirs(os.path.join(folder, sf), exist_ok=True)
        print("✅ Created folder structure")

        # Create base files
        for filename, content in FILES.items():
            formatted_content = content.format(project_name=project_name) if "{project_name}" in content else content
            with open(filename, "w") as f:
                f.write(formatted_content)
        print("✅ Created base files")

        # Initialize Git
        print("⚙️  Initializing Git...")
        subprocess.run(["git", "init"], check=True, stdout=subprocess.DEVNULL)
        
        # Initialize venv
        print("⚙️  Creating virtual environment (this may take a moment)...")
        subprocess.run([sys.executable, "-m", "venv", "venv"], check=True)
        
        print(f"\n✨ Project '{project_name}' created successfully!")
        print(f"👉 To get started:\n   cd {project_name}\n   source venv/bin/activate")

    except subprocess.CalledProcessError as e:
        print(f"\n❌ Error during subprocess execution: {e}")
        sys.exit(1)
    except OSError as e:
        print(f"\n❌ OS Error: {e}")
        sys.exit(1)
    except Exception as e:
        print(f"\n❌ Unexpected error: {e}")
        sys.exit(1)

def main():
    parser = argparse.ArgumentParser(description="Zero-Click Project Setup Tool")
    parser.add_argument("name", help="Name of the project to create")
    args = parser.parse_args()

    create_project(args.name)

if __name__ == "__main__":
    main()
