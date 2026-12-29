import firebase_admin
from firebase_admin import credentials, firestore
import pandas as pd

# 1. Initialize connection
cred = credentials.Certificate("serviceAccountKey.json")
firebase_admin.initialize_app(cred)
db = firestore.client()

# 2. Fetch the collection
collection_name = "users"  # Change this to any collection you want
docs = db.collection(collection_name).stream()
data = [{**doc.to_dict(), "document_id": doc.id} for doc in docs]

# 3. Convert to a DataFrame and export to CSV
if data:
    df = pd.DataFrame(data)
    df.to_csv("mindpilot_data.csv", index=False)
    print("Success! Data exported to 'my_firestore_data.csv' in your project root.")
else:
    print(f"No documents found in the '{collection_name}' collection.")
