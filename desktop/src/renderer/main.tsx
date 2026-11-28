import { createRoot } from 'react-dom/client'
import '@resources/tokens.css'
import './chrome/chrome.css'
import './app.css'
import { App } from './App'

createRoot(document.getElementById('root')!).render(<App />)
